import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';

import '../models/models.dart';
import '../utils/format.dart';
import 'biometric_service.dart';
import 'storage.dart';

const int kPinLength = 6;
const int _kMaxPinAttempts = 5;
const Duration _kRelockAfter = Duration(seconds: 30);

// Storage keys. Anything not listed here (username, password, email, name,
// rememberMe, assetList and one key per category name) belongs to the
// original version of the app and is only read during the upgrade.
const _kData = 'sd2_data';
const _kSetupDone = 'sd2_setup_done';
const _kLockOn = 'sd2_lock_on';
const _kBioOn = 'sd2_bio_on';
const _kPinSalt = 'sd2_pin_salt';
const _kPinHash = 'sd2_pin_hash';
const _kPinFails = 'sd2_pin_fails';
const _kPinLockUntil = 'sd2_pin_lock_until';

enum AppPhase { loading, error, legacySignIn, setup, locked, ready }

enum PinStatus { ok, wrong, lockedOut }

class PinResult {
  const PinResult(this.status, {this.attemptsLeft = 0, this.wait});
  final PinStatus status;
  final int attemptsLeft;
  final Duration? wait;
}

class TrendChange {
  const TrendChange(this.delta, this.percent, this.since);
  final double delta;
  final double? percent;
  final DateTime since;
}

class AppState extends ChangeNotifier {
  AppState({Storage? storage, BiometricService? biometrics})
      : _storage = storage ?? Storage(),
        _bio = biometrics ?? BiometricService();

  final Storage _storage;
  final BiometricService _bio;

  AppPhase phase = AppPhase.loading;
  String name = '';
  String legacyName = '';
  bool hideBalances = false;
  bool lockEnabled = false;
  bool biometricEnabled = false;
  bool biometricAvailable = false;
  String? storageError;

  List<AssetCategory> categories = [];
  List<Txn> transactions = []; // newest first
  List<Snapshot> snapshots = []; // oldest first

  DateTime? _backgroundedAt;
  int _idCounter = 0;

  double get total => categories.fold(0.0, (sum, c) => sum + c.balance);

  String fmt(double v, {bool signed = false}) =>
      hideBalances ? kHiddenMoney : formatMoney(v, signed: signed);

  // ---------------------------------------------------------------- startup

  Future<void> init() async {
    try {
      final raw = await _storage.readString(_kData);
      final setupDone = (await _storage.readString(_kSetupDone)) == 'true';
      lockEnabled = (await _storage.readString(_kLockOn)) == 'true';
      biometricAvailable = await _bio.isAvailable();
      biometricEnabled = lockEnabled &&
          biometricAvailable &&
          (await _storage.readString(_kBioOn)) == 'true';

      if (raw != null) {
        _loadFromJson(jsonDecode(raw) as Map<String, dynamic>);
      } else {
        await _migrateFromOriginalApp();
      }

      if (!setupDone) {
        final legacyPassword = await _storage.readString('password');
        legacyName = (await _storage.readString('name')) ?? '';
        phase = legacyPassword != null
            ? AppPhase.legacySignIn
            : AppPhase.setup;
      } else {
        phase = lockEnabled ? AppPhase.locked : AppPhase.ready;
        if (phase == AppPhase.ready) {
          _recordSnapshot();
          await _save();
        }
      }
    } catch (e) {
      // Never carry on with empty data here: that could overwrite real data.
      storageError = 'Could not read your saved data ($e).';
      phase = AppPhase.error;
    }
    notifyListeners();
  }

  Future<void> retryInit() async {
    storageError = null;
    categories = [];
    transactions = [];
    snapshots = [];
    phase = AppPhase.loading;
    notifyListeners();
    await init();
  }

  /// Carries balances over from the original version. The old keys are left
  /// untouched so nothing can be lost by the upgrade.
  Future<void> _migrateFromOriginalApp() async {
    final assets = await _storage.readAssetList();
    if (assets.isEmpty) return;

    final now = DateTime.now();
    var i = 0;
    for (final asset in assets) {
      double balance = 0.0;
      try {
        balance = await _storage.readFloat(asset.toLowerCase());
      } catch (_) {
        balance = 0.0;
      }
      if (balance.isNaN || balance.isInfinite) balance = 0.0;
      final id = _newId();
      final cat = AssetCategory(
        id: id,
        name: capitalise(asset),
        iconIndex: _suggestIcon(asset),
        colorIndex: i % 10,
        balance: _round2(balance),
        createdAt: now,
        updatedAt: now,
      );
      categories.add(cat);
      if (cat.balance != 0) {
        transactions.add(Txn(
          id: _newId(),
          categoryId: id,
          categoryName: cat.name,
          type: TxnType.opening,
          amount: cat.balance,
          delta: cat.balance,
          balanceAfter: cat.balance,
          note: 'Carried over from the previous version',
          at: now,
        ));
      }
      i++;
    }
    _recordSnapshot();
    await _save();
  }

  int _suggestIcon(String name) {
    final n = name.toLowerCase();
    bool has(List<String> words) => words.any(n.contains);
    if (has(['crypto', 'bitcoin', 'btc', 'eth', 'luno'])) return 2;
    if (has(['cash', 'physical'])) return 1;
    if (has(['bank', 'cheque', 'current', 'account'])) return 0;
    if (has(['saving', 'tfsa', 'fixed'])) return 5;
    if (has(['stock', 'share', 'etf', 'jse', 'equity', 'invest'])) return 3;
    if (has(['retire', 'pension', 'provident', 'annuity', 'ra '])) return 6;
    if (has(['property', 'house', 'home', 'bond'])) return 7;
    if (has(['car', 'vehicle'])) return 8;
    if (has(['gold', 'silver', 'metal', 'krugerrand'])) return 9;
    if (has(['business', 'company'])) return 10;
    return 15;
  }

  // -------------------------------------------------- upgrade sign-in (once)

  Future<bool> verifyLegacyLogin(String username, String password) async {
    final savedUser = await _storage.readString('username');
    final savedPass = await _storage.readString('password');
    return savedUser != null &&
        savedPass != null &&
        username.trim() == savedUser &&
        password == savedPass;
  }

  Future<bool> verifyLegacyEmail(String email) async {
    final saved = await _storage.readString('email');
    return saved != null && email.trim() == saved;
  }

  void finishLegacySignIn() {
    phase = AppPhase.setup;
    notifyListeners();
  }

  Future<void> _wipeLegacyCredentials() async {
    for (final key in ['username', 'password', 'email', 'name', 'rememberMe']) {
      await _storage.delete(key);
    }
  }

  // ------------------------------------------------------------------ setup

  Future<void> completeSetup({required String displayName, String? pin}) async {
    name = displayName.trim();
    if (pin != null) {
      await _storePin(pin);
      lockEnabled = true;
      await _storage.writeString(_kLockOn, 'true');
    } else {
      lockEnabled = false;
      await _storage.writeString(_kLockOn, 'false');
    }
    await _wipeLegacyCredentials();
    await _storage.writeString(_kSetupDone, 'true');
    _recordSnapshot();
    await _save();
    phase = AppPhase.ready;
    notifyListeners();
  }

  // -------------------------------------------------------------------- PIN

  String _hashPin(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    final saltBytes = utf8.encode(salt);
    for (var i = 0; i < 10000; i++) {
      bytes = sha256.convert([...bytes, ...saltBytes]).bytes;
    }
    return base64.encode(bytes);
  }

  Future<void> _storePin(String pin) async {
    final rnd = Random.secure();
    final salt =
        base64Url.encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    await _storage.writeString(_kPinSalt, salt);
    await _storage.writeString(_kPinHash, _hashPin(pin, salt));
    await _storage.writeString(_kPinFails, '0');
    await _storage.delete(_kPinLockUntil);
  }

  Future<Duration> pinLockRemaining() async {
    final until =
        int.tryParse(await _storage.readString(_kPinLockUntil) ?? '') ?? 0;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    return left > 0 ? Duration(milliseconds: left) : Duration.zero;
  }

  /// Checks a PIN. With [unlock] true (the lock screen) a correct PIN also
  /// opens the app.
  Future<PinResult> verifyPin(String pin, {bool unlock = true}) async {
    final wait = await pinLockRemaining();
    if (wait > Duration.zero) {
      return PinResult(PinStatus.lockedOut, wait: wait);
    }
    final salt = await _storage.readString(_kPinSalt);
    final hash = await _storage.readString(_kPinHash);
    if (salt == null || hash == null) {
      // Lock is switched on but no PIN exists: don't trap the user.
      lockEnabled = false;
      biometricEnabled = false;
      await _storage.writeString(_kLockOn, 'false');
      if (unlock) {
        phase = AppPhase.ready;
        _recordSnapshot();
      }
      notifyListeners();
      return const PinResult(PinStatus.ok);
    }

    if (_hashPin(pin, salt) == hash) {
      await _storage.writeString(_kPinFails, '0');
      await _storage.delete(_kPinLockUntil);
      if (unlock) {
        phase = AppPhase.ready;
        _recordSnapshot();
        await _save();
        notifyListeners();
      }
      return const PinResult(PinStatus.ok);
    }

    final fails =
        (int.tryParse(await _storage.readString(_kPinFails) ?? '') ?? 0) + 1;
    await _storage.writeString(_kPinFails, fails.toString());
    if (fails >= _kMaxPinAttempts) {
      final exponent = (fails - _kMaxPinAttempts).clamp(0, 7);
      final seconds = min(30 * pow(2, exponent).toInt(), 3600);
      final until = DateTime.now()
          .add(Duration(seconds: seconds))
          .millisecondsSinceEpoch;
      await _storage.writeString(_kPinLockUntil, until.toString());
      return PinResult(PinStatus.lockedOut, wait: Duration(seconds: seconds));
    }
    return PinResult(PinStatus.wrong,
        attemptsLeft: _kMaxPinAttempts - fails);
  }

  Future<void> enableLock(String pin) async {
    await _storePin(pin);
    lockEnabled = true;
    await _storage.writeString(_kLockOn, 'true');
    notifyListeners();
  }

  Future<void> changePin(String pin) async {
    await _storePin(pin);
    notifyListeners();
  }

  Future<void> disableLock() async {
    for (final k in [_kPinSalt, _kPinHash, _kPinFails, _kPinLockUntil]) {
      await _storage.delete(k);
    }
    lockEnabled = false;
    biometricEnabled = false;
    await _storage.writeString(_kLockOn, 'false');
    await _storage.writeString(_kBioOn, 'false');
    notifyListeners();
  }

  Future<bool> authenticateBiometric(String reason) =>
      _bio.authenticate(reason);

  Future<void> setBiometricEnabled(bool value) async {
    biometricEnabled = value && lockEnabled && biometricAvailable;
    await _storage.writeString(_kBioOn, biometricEnabled.toString());
    notifyListeners();
  }

  /// Opens the app after the system fingerprint prompt succeeded.
  Future<void> unlockWithBiometric() async {
    if (phase != AppPhase.locked) return;
    phase = AppPhase.ready;
    _recordSnapshot();
    notifyListeners();
    await _save();
  }

  void onBackgrounded() {
    _backgroundedAt ??= DateTime.now();
  }

  /// Returns true if the app just locked itself.
  bool onResumed() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    if (since == null) return false;
    if (lockEnabled &&
        phase == AppPhase.ready &&
        DateTime.now().difference(since) > _kRelockAfter) {
      phase = AppPhase.locked;
      notifyListeners();
      return true;
    }
    return false;
  }

  // ------------------------------------------------------------- categories

  Future<void> addCategory({
    required String name,
    required int iconIndex,
    required int colorIndex,
    double opening = 0,
  }) async {
    final now = DateTime.now();
    final id = _newId();
    final cat = AssetCategory(
      id: id,
      name: name.trim(),
      iconIndex: iconIndex,
      colorIndex: colorIndex,
      balance: _round2(opening),
      createdAt: now,
      updatedAt: now,
    );
    categories.add(cat);
    if (cat.balance != 0) {
      transactions.insert(
        0,
        Txn(
          id: _newId(),
          categoryId: id,
          categoryName: cat.name,
          type: TxnType.opening,
          amount: cat.balance,
          delta: cat.balance,
          balanceAfter: cat.balance,
          note: '',
          at: now,
        ),
      );
    }
    await _commit();
  }

  Future<void> editCategory(
    String id, {
    required String name,
    required int iconIndex,
    required int colorIndex,
  }) async {
    final cat = categories.firstWhere((c) => c.id == id);
    cat.name = name.trim();
    cat.iconIndex = iconIndex;
    cat.colorIndex = colorIndex;
    for (final t in transactions) {
      if (t.categoryId == id) t.categoryName = cat.name;
    }
    await _commit();
  }

  /// Removes a category. Its past entries stay in History.
  Future<void> deleteCategory(String id) async {
    categories.removeWhere((c) => c.id == id);
    await _commit();
  }

  bool nameTaken(String name, {String? exceptId}) {
    final n = name.trim().toLowerCase();
    return categories.any((c) => c.id != exceptId && c.name.toLowerCase() == n);
  }

  // -------------------------------------------------------------- balances

  Future<Txn> applyUpdate({
    required String categoryId,
    required TxnType type,
    required double amount,
    String note = '',
  }) async {
    final cat = categories.firstWhere((c) => c.id == categoryId);
    final now = DateTime.now();
    double delta;
    switch (type) {
      case TxnType.add:
      case TxnType.opening:
        delta = amount;
        break;
      case TxnType.subtract:
        delta = -amount;
        break;
      case TxnType.set:
        delta = amount - cat.balance;
        break;
    }
    final newBalance = _round2(cat.balance + delta);
    cat.balance = newBalance;
    cat.updatedAt = now;
    final txn = Txn(
      id: _newId(),
      categoryId: categoryId,
      categoryName: cat.name,
      type: type,
      amount: amount,
      delta: _round2(delta),
      balanceAfter: newBalance,
      note: note.trim(),
      at: now,
    );
    transactions.insert(0, txn);
    await _commit();
    return txn;
  }

  /// Reverses the most recent entry for a category (used by the UNDO button).
  Future<void> undo(Txn txn) async {
    final latestForCategory = _latestFor(txn.categoryId);
    if (latestForCategory == null || latestForCategory.id != txn.id) return;

    final idx = categories.indexWhere((c) => c.id == txn.categoryId);
    transactions.removeWhere((t) => t.id == txn.id);
    if (idx != -1) {
      final cat = categories[idx];
      cat.balance = _round2(cat.balance - txn.delta);
      cat.updatedAt = _latestFor(cat.id)?.at ?? cat.createdAt;
    }
    await _commit();
  }

  Txn? _latestFor(String categoryId) {
    for (final t in transactions) {
      if (t.categoryId == categoryId) return t;
    }
    return null;
  }

  // ---------------------------------------------------------------- profile

  Future<void> setName(String value) async {
    name = value.trim();
    await _commit();
  }

  Future<void> setHideBalances(bool value) async {
    hideBalances = value;
    notifyListeners();
    await _save();
  }

  // ------------------------------------------------------------------ trend

  TrendChange? changeOver(Duration window) {
    if (snapshots.length < 2) return null;
    final cutoff = DateTime.now().subtract(window);
    Snapshot base = snapshots.first;
    for (final s in snapshots) {
      if (!s.at.isAfter(cutoff)) base = s;
    }
    if (identical(base, snapshots.last)) return null;
    final delta = total - base.value;
    final pct = base.value.abs() > 0.009 ? delta / base.value.abs() * 100 : null;
    return TrendChange(delta, pct, base.at);
  }

  // ------------------------------------------------------- backup / restore

  String exportBackup() {
    return jsonEncode({
      'app': 'stature_sum',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': _toJson(),
    });
  }

  String exportCsv() {
    final b = StringBuffer('Date,Category,Type,Amount,Change,Balance after,Note\n');
    for (final t in transactions) {
      final d = t.at;
      final date =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} ${timeLabel(d)}';
      b.writeln([
        date,
        csvEscape(t.categoryName),
        t.type.label,
        t.amount.toStringAsFixed(2),
        t.delta.toStringAsFixed(2),
        t.balanceAfter.toStringAsFixed(2),
        csvEscape(t.note),
      ].join(','));
    }
    return b.toString();
  }

  /// Replaces categories, history and trend data with the backup contents.
  /// Throws [FormatException] with a readable message if it isn't valid.
  Future<void> importBackup(String text) async {
    final Map<String, dynamic> decoded;
    try {
      final obj = jsonDecode(text.trim());
      if (obj is! Map<String, dynamic>) throw const FormatException();
      decoded = obj;
    } catch (_) {
      throw const FormatException(
          'That doesn\'t look like a Stature Sum backup.');
    }
    if (decoded['app'] != 'stature_sum' || decoded['data'] is! Map) {
      throw const FormatException(
          'That doesn\'t look like a Stature Sum backup.');
    }
    try {
      _loadFromJson(decoded['data'] as Map<String, dynamic>,
          keepProfile: true);
    } catch (_) {
      throw const FormatException(
          'The backup is damaged and could not be read.');
    }
    _recordSnapshot();
    await _commit();
  }

  Future<void> resetAll() async {
    await _storage.deleteAll();
    categories = [];
    transactions = [];
    snapshots = [];
    name = '';
    legacyName = '';
    hideBalances = false;
    lockEnabled = false;
    biometricEnabled = false;
    storageError = null;
    phase = AppPhase.setup;
    notifyListeners();
  }

  // ---------------------------------------------------------------- helpers

  double _round2(double v) => (v * 100).roundToDouble() / 100;

  String _newId() {
    _idCounter++;
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}$_idCounter';
  }

  void _recordSnapshot() {
    if (categories.isEmpty) return;
    final now = DateTime.now();
    final snap = Snapshot(now, _round2(total));
    if (snapshots.isNotEmpty && sameDay(snapshots.last.at, now)) {
      snapshots[snapshots.length - 1] = snap;
    } else {
      snapshots.add(snap);
    }
    if (snapshots.length > 3650) {
      snapshots = snapshots.sublist(snapshots.length - 3650);
    }
  }

  Future<void> _commit() async {
    _recordSnapshot();
    notifyListeners();
    await _save();
  }

  Map<String, dynamic> _toJson() => {
        'name': name,
        'hide': hideBalances,
        'categories': categories.map((c) => c.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'snapshots': snapshots.map((s) => s.toJson()).toList(),
      };

  void _loadFromJson(Map<String, dynamic> m, {bool keepProfile = false}) {
    final cats = (m['categories'] as List? ?? [])
        .map((e) => AssetCategory.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final txns = (m['transactions'] as List? ?? [])
        .map((e) => Txn.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final snaps = (m['snapshots'] as List? ?? [])
        .map((e) => Snapshot.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    txns.sort((a, b) => b.at.compareTo(a.at));
    snaps.sort((a, b) => a.at.compareTo(b.at));
    categories = cats;
    transactions = txns;
    snapshots = snaps;
    if (!keepProfile) {
      name = (m['name'] as String?) ?? '';
      hideBalances = (m['hide'] as bool?) ?? false;
    }
  }

  Future<void> _save() async {
    try {
      await _storage.writeString(_kData, jsonEncode(_toJson()));
      if (storageError != null) {
        storageError = null;
        notifyListeners();
      }
    } catch (e) {
      storageError =
          'Your last change could not be saved on this device. Back up your data now.';
      notifyListeners();
    }
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  /// Use in build methods: rebuilds when the data changes.
  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }

  /// Use in callbacks: does not subscribe to changes.
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }
}
