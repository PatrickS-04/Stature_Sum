import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String? _filter; // category id, null = all

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (_filter != null && !s.categories.any((c) => c.id == _filter)) {
      _filter = null;
    }
    final txns = s.transactions
        .where((t) => _filter == null || t.categoryId == _filter)
        .toList();

    // Flatten into date headers + entries.
    final items = <Object>[];
    DateTime? last;
    for (final t in txns) {
      if (last == null || !sameDay(last, t.at)) {
        items.add(dayLabel(t.at));
        last = t.at;
      }
      items.add(t);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text('History',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 12),
        if (s.categories.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                AppChip(
                  label: 'All',
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                for (final c in s.categories) ...[
                  const SizedBox(width: 8),
                  AppChip(
                    label: c.name,
                    icon: c.icon,
                    iconColor: c.color,
                    selected: _filter == c.id,
                    onTap: () => setState(() => _filter = c.id),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Nothing here yet.\nEvery time you add, subtract or set a balance it shows up here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    if (item is String) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 8),
                        child: Text(item,
                            style: const TextStyle(
                                color: Colors.white60,
                                fontWeight: FontWeight.w600)),
                      );
                    }
                    return _TxnTile(state: s, txn: item as Txn);
                  },
                ),
        ),
      ],
    );
  }
}

class _TxnTile extends StatelessWidget {
  const _TxnTile({required this.state, required this.txn});
  final AppState state;
  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final t = txn;
    IconData icon;
    Color color;
    switch (t.type) {
      case TxnType.add:
        icon = Icons.arrow_upward;
        color = AppColors.positive;
        break;
      case TxnType.subtract:
        icon = Icons.arrow_downward;
        color = AppColors.negative;
        break;
      case TxnType.set:
        icon = Icons.edit;
        color = AppColors.gold;
        break;
      case TxnType.opening:
        icon = Icons.flag;
        color = AppColors.gold;
        break;
    }
    final subtitle = [
      t.type.label,
      if (t.note.isNotEmpty) t.note,
      timeLabel(t.at),
    ].join('  \u00B7  ');

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.18),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                state.fmt(t.delta, signed: true),
                style: moneyStyle(
                  15,
                  color: t.delta > 0
                      ? AppColors.positive
                      : (t.delta < 0 ? AppColors.negative : Colors.white70),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                state.fmt(t.balanceAfter),
                style: moneyStyle(11,
                    weight: FontWeight.normal, color: Colors.white38),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
