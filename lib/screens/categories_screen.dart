import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/sheets.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  Future<void> _confirmDelete(
      BuildContext context, AppState s, AssetCategory c) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: Text('Delete ${c.name}?'),
        content: Text(
          'Its balance of ${formatMoney(c.balance)} will no longer count towards your total. Its past entries stay in History.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: AppColors.negative)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.deleteCategory(c.id);
      showAppSnack(messenger, '${c.name} deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cats = s.categories;
    final sum = cats.where((c) => c.balance > 0).fold(0.0, (a, c) => a + c.balance);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Categories',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            ),
            FilledButton.icon(
              onPressed: () => showCategorySheet(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text('Tap a category to edit it.',
            style: TextStyle(color: Colors.white54)),
        const SizedBox(height: 16),
        if (cats.isEmpty)
          const AppCard(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'No categories yet.\nAdd one for each place your money sits.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
            ),
          ),
        for (final c in cats)
          AppCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            onTap: () => showCategorySheet(context, edit: c),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: c.color.withValues(alpha: 0.2),
                  child: Icon(c.icon, color: c.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        c.balance > 0 && sum > 0
                            ? '${(c.balance / sum * 100).toStringAsFixed(1)}% of total'
                            : 'Not counted in the split',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                Text(
                  s.fmt(c.balance),
                  style: moneyStyle(16,
                      color: c.balance < 0 ? AppColors.negative : Colors.white),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white54),
                  color: AppColors.navBar,
                  onSelected: (v) {
                    if (v == 'edit') showCategorySheet(context, edit: c);
                    if (v == 'update') {
                      showUpdateSheet(context, categoryId: c.id);
                    }
                    if (v == 'delete') _confirmDelete(context, s, c);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'update', child: Text('Update balance')),
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete',
                          style: TextStyle(color: AppColors.negative)),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
