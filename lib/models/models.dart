import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AssetCategory {
  AssetCategory({
    required this.id,
    required this.name,
    required this.iconIndex,
    required this.colorIndex,
    required this.balance,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  String name;
  int iconIndex;
  int colorIndex;
  double balance;
  final DateTime createdAt;
  DateTime updatedAt;

  IconData get icon => kCategoryIcons[iconIndex % kCategoryIcons.length];
  Color get color => kCategoryPalette[colorIndex % kCategoryPalette.length];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': iconIndex,
        'color': colorIndex,
        'balance': balance,
        'created': createdAt.millisecondsSinceEpoch,
        'updated': updatedAt.millisecondsSinceEpoch,
      };

  static AssetCategory fromJson(Map<String, dynamic> m) => AssetCategory(
        id: m['id'] as String,
        name: m['name'] as String,
        iconIndex: (m['icon'] as num?)?.toInt() ?? 15,
        colorIndex: (m['color'] as num?)?.toInt() ?? 0,
        balance: (m['balance'] as num?)?.toDouble() ?? 0.0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            (m['created'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            (m['updated'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch),
      );
}

enum TxnType { add, subtract, set, opening }

extension TxnTypeLabel on TxnType {
  String get label {
    switch (this) {
      case TxnType.add:
        return 'Added';
      case TxnType.subtract:
        return 'Subtracted';
      case TxnType.set:
        return 'Balance set';
      case TxnType.opening:
        return 'Opening balance';
    }
  }
}

/// One entry in the history log.
class Txn {
  Txn({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.type,
    required this.amount,
    required this.delta,
    required this.balanceAfter,
    required this.note,
    required this.at,
  });

  final String id;
  final String categoryId;
  String categoryName;
  final TxnType type;

  /// The number the user typed.
  final double amount;

  /// How much the balance actually changed (+/-).
  final double delta;
  final double balanceAfter;
  final String note;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'id': id,
        'cid': categoryId,
        'cname': categoryName,
        'type': type.name,
        'amount': amount,
        'delta': delta,
        'after': balanceAfter,
        'note': note,
        'at': at.millisecondsSinceEpoch,
      };

  static Txn fromJson(Map<String, dynamic> m) => Txn(
        id: m['id'] as String,
        categoryId: m['cid'] as String,
        categoryName: (m['cname'] as String?) ?? 'Unknown',
        type: TxnType.values.firstWhere(
          (e) => e.name == m['type'],
          orElse: () => TxnType.add,
        ),
        amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
        delta: (m['delta'] as num?)?.toDouble() ?? 0.0,
        balanceAfter: (m['after'] as num?)?.toDouble() ?? 0.0,
        note: (m['note'] as String?) ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(
            (m['at'] as num?)?.toInt() ?? 0),
      );
}

/// Total wealth recorded at a point in time (one per day, updated as you go).
class Snapshot {
  const Snapshot(this.at, this.value);
  final DateTime at;
  final double value;

  Map<String, dynamic> toJson() =>
      {'t': at.millisecondsSinceEpoch, 'v': value};

  static Snapshot fromJson(Map<String, dynamic> m) => Snapshot(
        DateTime.fromMillisecondsSinceEpoch((m['t'] as num).toInt()),
        (m['v'] as num).toDouble(),
      );
}
