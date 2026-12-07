import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/pin_widgets.dart';

const String kAppVersion = '2.0.0';

const String kPrivacyText =
    'Stature Sum keeps everything on your own device. The balances, history '
    'and settings you enter are stored locally and are never sent to us or to '
    'anyone else. The app has no accounts, no analytics and no advertising.\n\n'
    'Because nothing is stored online, clearing this app\'s data (or your '
    'browser\'s site data, for the web version) deletes it. Use "Copy backup" '
    'in Settings to keep a copy somewhere safe.\n\n'
    'The app lock PIN is stored as a salted hash, never as plain text. It '
    'stops casual snooping, but it does not encrypt your data.';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context, AppState s) async {
    final controller = TextEditingController(text: s.name);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(color: Colors.white),
          decoration: fieldDecoration('Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.trim().isNotEmpty) await s.setName(result);
  }

  Future<void> _toggleLock(BuildContext context, AppState s, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    if (on) {
      final pin = await Navigator.of(context).push<String>(
        MaterialPageRoute(
            builder: (_) => const PinCreatePage(title: 'Set up app lock')),
      );
      if (pin == null) return;
      await s.enableLock(pin);
      showAppSnack(messenger, 'App lock is on');
    } else {
      final ok = await requirePin(context, title: 'Turn off app lock');
      if (!ok) return;
      await s.disableLock();
      showAppSnack(messenger, 'App lock is off');
    }
  }

  Future<void> _toggleBiometric(
      BuildContext context, AppState s, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!on) {
      await s.setBiometricEnabled(false);
      showAppSnack(messenger, 'Fingerprint unlock is off');
      return;
    }
    final ok = await s.authenticateBiometric(
        'Confirm your fingerprint to turn this on');
    if (ok) {
      await s.setBiometricEnabled(true);
      showAppSnack(messenger, 'Fingerprint unlock is on');
    } else {
      showAppSnack(
        messenger,
        'Fingerprint wasn\'t confirmed, so it stays off.',
        error: true,
      );
    }
  }

  Future<void> _changePin(BuildContext context, AppState s) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final ok = await requirePin(context, title: 'Enter current PIN');
    if (!ok) return;
    final pin = await nav.push<String>(
      MaterialPageRoute(
          builder: (_) => const PinCreatePage(title: 'Choose a new PIN')),
    );
    if (pin == null) return;
    await s.changePin(pin);
    showAppSnack(messenger, 'PIN changed');
  }

  Future<void> _copy(BuildContext context, String text, String message) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    showAppSnack(messenger, message);
  }

  Future<void> _restore(BuildContext context, AppState s) async {
    final controller = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.charcoal,
          title: const Text('Restore from backup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paste the backup text you copied earlier. This replaces the categories and history currently in the app.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 6,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: fieldDecoration('Backup text')
                      .copyWith(errorText: error),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await s.importBackup(controller.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                  showAppSnack(
                    messenger,
                    'Restored ${s.categories.length} categories and ${s.transactions.length} entries',
                  );
                } on FormatException catch (e) {
                  setLocal(() => error = e.message);
                }
              },
              child: const Text('Restore'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _reset(BuildContext context, AppState s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: const Text('Erase all data?'),
        content: const Text(
          'This deletes every category, balance and history entry on this device. It can\'t be undone unless you have a backup.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Erase everything',
                style: TextStyle(color: AppColors.negative)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (s.lockEnabled) {
      final pinOk = await requirePin(context, title: 'Confirm with your PIN');
      if (!pinOk) return;
    }
    await s.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        const Text('Settings',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        _Section(title: 'Profile', children: [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Name'),
            subtitle: Text(s.name.isEmpty ? 'Not set' : s.name),
            trailing: const Icon(Icons.chevron_right, color: Colors.white38),
            onTap: () => _editName(context, s),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.visibility_off_outlined),
            title: const Text('Hide balances'),
            subtitle: const Text('Show dots instead of amounts'),
            value: s.hideBalances,
            onChanged: s.setHideBalances,
          ),
        ]),
        _Section(title: 'Security', children: [
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: const Text('App lock'),
            subtitle: const Text('Ask for a PIN when you open the app'),
            value: s.lockEnabled,
            onChanged: (v) => _toggleLock(context, s, v),
          ),
          if (s.lockEnabled && s.biometricAvailable)
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: const Text('Fingerprint unlock'),
              subtitle: const Text(
                  'Open the app with the fingerprint (or face) set up on your phone. Your PIN still works.'),
              value: s.biometricEnabled,
              onChanged: (v) => _toggleBiometric(context, s, v),
            ),
          if (s.lockEnabled)
            ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: const Text('Change PIN'),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: () => _changePin(context, s),
            ),
        ]),
        _Section(title: 'Your data', children: [
          ListTile(
            leading: const Icon(Icons.copy_all_outlined),
            title: const Text('Copy backup'),
            subtitle: const Text('Copies everything as text to paste somewhere safe'),
            onTap: () => _copy(
              context,
              s.exportBackup(),
              'Backup copied. Paste it into a note or email to yourself.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restore from backup'),
            onTap: () => _restore(context, s),
          ),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Copy history as CSV'),
            subtitle: const Text('For spreadsheets'),
            onTap: () => _copy(context, s.exportCsv(), 'History copied as CSV'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined,
                color: AppColors.negative),
            title: const Text('Erase all data',
                style: TextStyle(color: AppColors.negative)),
            onTap: () => _reset(context, s),
          ),
        ]),
        _Section(title: 'About', children: [
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy'),
            trailing: const Icon(Icons.chevron_right, color: Colors.white38),
            onTap: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: AppColors.charcoal,
                title: const Text('Privacy'),
                content: const SingleChildScrollView(child: Text(kPrivacyText)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close')),
                ],
              ),
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Stature Sum'),
            subtitle: Text('Version $kAppVersion'),
          ),
        ]),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text(title.toUpperCase(),
                style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1)),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.charcoal,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}
