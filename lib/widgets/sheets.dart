import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

Future<T?> _showSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: builder,
  );
}

Future<void> showUpdateSheet(
  BuildContext context, {
  String? categoryId,
  TxnType type = TxnType.add,
}) {
  return _showSheet<void>(
    context,
    (_) => UpdateSheet(initialCategoryId: categoryId, initialType: type),
  );
}

Future<void> showCategorySheet(BuildContext context, {AssetCategory? edit}) {
  return _showSheet<void>(context, (_) => CategorySheet(edit: edit));
}

Widget _handle() => Center(
      child: Container(
        width: 42,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white24,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );

/// Same rules as the original app: no comma, must be a number.
String? _validateNumber(String? raw,
    {required bool isRequired, required String emptyMessage, bool allowNegative = false, bool mustBePositive = false}) {
  final v = (raw ?? '').trim();
  if (v.isEmpty) return isRequired ? emptyMessage : null;
  if (v.contains(',')) return "Invalid Amount. Must have a '.', not a ','";
  final n = double.tryParse(v);
  if (n == null || !n.isFinite) return 'Please enter a valid number';
  if (n.abs() > 1e12) return 'That number is too large';
  if (mustBePositive && n <= 0) return 'Amount must be greater than zero';
  if (!allowNegative && n < 0) return 'Amount cannot be negative';
  return null;
}

// ---------------------------------------------------------------- update

class UpdateSheet extends StatefulWidget {
  const UpdateSheet({super.key, this.initialCategoryId, required this.initialType});
  final String? initialCategoryId;
  final TxnType initialType;

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late TxnType _type = widget.initialType;
  String? _categoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final state = AppScope.read(context);
    if (_categoryId == null) {
      showAppSnack(ScaffoldMessenger.of(context), 'Choose a category first.',
          error: true);
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final amount = double.parse(_amount.text.trim());
    final cat = state.categories.firstWhere((c) => c.id == _categoryId);

    if (_type == TxnType.subtract && cat.balance - amount < 0) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.charcoal,
          title: const Text('Go below zero?'),
          content: Text(
            'This takes ${cat.name} to ${formatMoney(cat.balance - amount)}. Continue?',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Continue')),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final txn = await state.applyUpdate(
      categoryId: cat.id,
      type: _type,
      amount: amount,
      note: _note.text,
    );
    nav.pop();

    final money = formatMoney(amount);
    final message = switch (_type) {
      TxnType.add => 'Added $money to ${cat.name}',
      TxnType.subtract => 'Subtracted $money from ${cat.name}',
      TxnType.set => '${cat.name} balance set to $money',
      TxnType.opening => '${cat.name} updated',
    };
    showAppSnack(
      messenger,
      message,
      action: SnackBarAction(
        label: 'UNDO',
        textColor: Colors.white,
        onPressed: () => state.undo(txn),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cats = state.categories;
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    if (cats.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 28 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _handle(),
            const Icon(Icons.category_outlined, size: 40, color: Colors.white54),
            const SizedBox(height: 12),
            const Text('Create a category first',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text(
              'Categories are the places your money sits, like a bank account or crypto.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                showCategorySheet(nav.context);
              },
              child: const Text('Add a category'),
            ),
          ],
        ),
      );
    }

    final selected = cats.where((c) => c.id == _categoryId).toList();
    final parsed = double.tryParse(_amount.text.trim());
    double? preview;
    if (selected.isNotEmpty && parsed != null && parsed.isFinite) {
      final bal = selected.first.balance;
      preview = switch (_type) {
        TxnType.add => bal + parsed,
        TxnType.subtract => bal - parsed,
        TxnType.set => parsed,
        TxnType.opening => bal + parsed,
      };
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _handle(),
              const Text('Update balance',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              AppSegmented<TxnType>(
                value: _type,
                onChanged: (t) => setState(() => _type = t),
                options: const [
                  (TxnType.add, 'Add', Icons.add),
                  (TxnType.subtract, 'Subtract', Icons.remove),
                  (TxnType.set, 'Set balance', Icons.edit),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Category', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in cats)
                    AppChip(
                      label: c.name,
                      icon: c.icon,
                      iconColor: c.color,
                      selected: c.id == _categoryId,
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _amount,
                autofocus: widget.initialCategoryId != null,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true, signed: true),
                style: moneyStyle(18, weight: FontWeight.w600),
                decoration: fieldDecoration(
                  _type == TxnType.set ? 'New balance' : 'Amount',
                  prefixText: 'R ',
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) => _validateNumber(
                  v,
                  isRequired: true,
                  emptyMessage: switch (_type) {
                    TxnType.add =>
                      'An amount is required if you want to add to your total',
                    TxnType.subtract =>
                      'An amount is required if you want to subtract from your total',
                    _ => 'Enter the new balance',
                  },
                  allowNegative: _type == TxnType.set,
                  mustBePositive:
                      _type == TxnType.add || _type == TxnType.subtract,
                ),
              ),
              if (preview != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'New ${selected.first.name} balance: ${formatMoney(preview)}',
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(color: Colors.white),
                decoration: fieldDecoration('Note (optional)',
                    hint: 'e.g. Salary, monthly top-up'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  switch (_type) {
                    TxnType.add => 'Add to total',
                    TxnType.subtract => 'Subtract from total',
                    _ => 'Save balance',
                  },
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- category

class CategorySheet extends StatefulWidget {
  const CategorySheet({super.key, this.edit});
  final AssetCategory? edit;

  @override
  State<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<CategorySheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  final _opening = TextEditingController();
  late int _icon = widget.edit?.iconIndex ?? 15;
  late int _color = widget.edit?.colorIndex ?? 0;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final name = _name.text.trim();
    setState(() => _saving = true);
    if (widget.edit == null) {
      final opening = double.tryParse(_opening.text.trim()) ?? 0.0;
      await state.addCategory(
          name: name, iconIndex: _icon, colorIndex: _color, opening: opening);
      nav.pop();
      showAppSnack(messenger, '$name added');
    } else {
      await state.editCategory(widget.edit!.id,
          name: name, iconIndex: _icon, colorIndex: _color);
      nav.pop();
      showAppSnack(messenger, '$name updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.read(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final editing = widget.edit != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _handle(),
              Text(editing ? 'Edit category' : 'New category',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                maxLength: 24,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white),
                decoration: fieldDecoration('Category name',
                    hint: 'e.g. Savings, Crypto, ETFs'),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return 'Please enter a category name';
                  if (state.nameTaken(t, exceptId: widget.edit?.id)) {
                    return 'Asset already exists';
                  }
                  return null;
                },
              ),
              if (!editing) ...[
                const SizedBox(height: 6),
                TextFormField(
                  controller: _opening,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  style: moneyStyle(16, weight: FontWeight.w600),
                  decoration: fieldDecoration('Starting balance (optional)',
                      prefixText: 'R '),
                  validator: (v) => _validateNumber(v,
                      isRequired: false, emptyMessage: ''),
                ),
              ],
              const SizedBox(height: 18),
              const Text('Icon', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < kCategoryIcons.length; i++)
                    GestureDetector(
                      onTap: () => setState(() => _icon = i),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _icon
                              ? kCategoryPalette[_color].withValues(alpha: 0.25)
                              : Colors.white.withValues(alpha: 0.06),
                          border: Border.all(
                            color: i == _icon
                                ? kCategoryPalette[_color]
                                : Colors.white24,
                            width: i == _icon ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          kCategoryIcons[i],
                          color: i == _icon
                              ? kCategoryPalette[_color]
                              : Colors.white60,
                          size: 22,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Colour', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < kCategoryPalette.length; i++)
                    GestureDetector(
                      onTap: () => setState(() => _color = i),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: kCategoryPalette[i],
                          border: Border.all(
                            color: i == _color ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(editing ? 'Save changes' : 'Add category',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
