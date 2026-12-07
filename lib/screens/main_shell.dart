import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/charts.dart';
import '../widgets/sheets.dart';
import 'categories_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _index,
            children: [
              DashboardScreen(onManage: () => setState(() => _index = 1)),
              const CategoriesScreen(),
              const HistoryScreen(),
              const SettingsScreen(),
            ],
          ),
        ),
        floatingActionButton: _index == 3
            ? null
            : FloatingActionButton.extended(
                onPressed: () => showUpdateSheet(context),
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.charcoal,
                icon: const Icon(Icons.swap_vert),
                label: const Text('Update',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.navBar,
            indicatorColor: AppColors.gold.withValues(alpha: 0.2),
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                color: states.contains(WidgetState.selected)
                    ? AppColors.gold
                    : Colors.white60,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: states.contains(WidgetState.selected)
                    ? AppColors.gold
                    : Colors.white60,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.category_outlined),
                  selectedIcon: Icon(Icons.category),
                  label: 'Categories'),
              NavigationDestination(
                  icon: Icon(Icons.history),
                  selectedIcon: Icon(Icons.history),
                  label: 'History'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings'),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- dashboard

const _sectionTitle =
    TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white);

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onManage});
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final stale = s.categories
        .where((c) => DateTime.now().difference(c.updatedAt).inDays >= 30)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        _Header(state: s),
        const SizedBox(height: 16),
        if (s.storageError != null) _ErrorBanner(text: s.storageError!),
        _TotalCard(state: s),
        const SizedBox(height: 16),
        if (s.categories.isEmpty)
          _EmptyState()
        else ...[
          if (stale.isNotEmpty) ...[
            _StaleBanner(stale: stale),
            const SizedBox(height: 16),
          ],
          _AllocationCard(state: s),
          const SizedBox(height: 16),
          AppCard(child: TrendChart(state: s)),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Text('Your categories', style: _sectionTitle)),
              TextButton(
                onPressed: onManage,
                child: const Text('Manage'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final c in s.categories) _CategoryRow(state: s, category: c),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          'assets/stature_sum_logo.png',
          height: 64,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.savings, color: AppColors.gold, size: 36),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting(),
                  style: const TextStyle(color: Colors.white60, fontSize: 13)),
              Text(
                state.name.isEmpty ? 'Stature Sum' : state.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: state.hideBalances ? 'Show balances' : 'Hide balances',
          onPressed: () => state.setHideBalances(!state.hideBalances),
          icon: Icon(
            state.hideBalances ? Icons.visibility_off : Icons.visibility,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.negative.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.negative),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.negative),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final change = state.changeOver(const Duration(days: 30));
    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Stature Sum / Total Wealth',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: state.total),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                state.hideBalances ? kHiddenMoney : formatMoney(v),
                style: moneyStyle(38, color: AppColors.gold),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (change == null)
            const Text('Your 30-day trend starts building from today',
                style: TextStyle(color: Colors.white54, fontSize: 13))
          else
            _ChangeLine(state: state, change: change),
        ],
      ),
    );
  }
}

class _ChangeLine extends StatelessWidget {
  const _ChangeLine({required this.state, required this.change});
  final AppState state;
  final TrendChange change;

  @override
  Widget build(BuildContext context) {
    final up = change.delta >= 0;
    final color = change.delta == 0
        ? Colors.white60
        : (up ? AppColors.positive : AppColors.negative);
    final pct = change.percent == null
        ? ''
        : ' (${change.percent!.abs().toStringAsFixed(1)}%)';
    return Row(
      children: [
        Icon(
          change.delta == 0
              ? Icons.remove
              : (up ? Icons.arrow_drop_up : Icons.arrow_drop_down),
          color: color,
          size: 26,
        ),
        Flexible(
          child: Text(
            '${state.hideBalances ? '' : '${formatMoney(change.delta.abs())}'}$pct since ${dayLabel(change.since).toLowerCase()}',
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.add_chart, color: AppColors.gold, size: 44),
          const SizedBox(height: 12),
          const Text('Start by adding a category',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text(
            'A category is a place your money sits: a bank account, crypto, shares, cash.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => showCategorySheet(context),
            icon: const Icon(Icons.add),
            label: const Text('Add category'),
          ),
        ],
      ),
    );
  }
}

class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.stale});
  final List<AssetCategory> stale;

  @override
  Widget build(BuildContext context) {
    final first = stale.first;
    final text = stale.length == 1
        ? '${first.name} hasn\'t been updated for ${agoLabel(first.updatedAt).replaceAll(' ago', '')}.'
        : '${stale.length} categories haven\'t been updated in over a month.';
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => showUpdateSheet(context, categoryId: first.id, type: TxnType.set),
      child: Row(
        children: [
          const Icon(Icons.update, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13.5)),
          ),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ],
      ),
    );
  }
}

class _AllocationCard extends StatelessWidget {
  const _AllocationCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final cats = state.categories;
    final positives = cats.where((c) => c.balance > 0).toList();
    final sum = positives.fold(0.0, (a, c) => a + c.balance);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Where your money is', style: _sectionTitle),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 180,
              height: 180,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, p, _) => CustomPaint(
                  painter: DonutPainter(
                    values: positives.map((c) => c.balance).toList(),
                    colors: positives.map((c) => c.color).toList(),
                    progress: p,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${cats.length}',
                            style: const TextStyle(
                                fontSize: 30, fontWeight: FontWeight.bold)),
                        Text(cats.length == 1 ? 'category' : 'categories',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (final c in cats)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration:
                        BoxDecoration(color: c.color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  Text(
                    c.balance > 0 && sum > 0
                        ? '${(c.balance / sum * 100).toStringAsFixed(1)}%'
                        : '\u2014',
                    style: moneyStyle(14, color: Colors.white70),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.state, required this.category});
  final AppState state;
  final AssetCategory category;

  @override
  Widget build(BuildContext context) {
    final c = category;
    final isStale = DateTime.now().difference(c.updatedAt).inDays >= 30;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => showUpdateSheet(context, categoryId: c.id),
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
                  'Updated ${agoLabel(c.updatedAt)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isStale ? AppColors.warning : Colors.white54,
                  ),
                ),
              ],
            ),
          ),
          Text(
            state.fmt(c.balance),
            style: moneyStyle(16,
                color: c.balance < 0 ? AppColors.negative : Colors.white),
          ),
        ],
      ),
    );
  }
}
