import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/app_theme.dart';
import '../auth/auth_service.dart';
import '../data/sync_engine.dart';
import '../finance/finance_format.dart';
import '../finance/finance_models.dart';
import '../finance/finance_repository.dart';
import '../finance/finance_rules.dart';
import '../finance/finance_statistics.dart';
import '../widgets/app_dock.dart';
import '../widgets/balance_hero.dart';
import '../widgets/cache_status_banner.dart';
import '../widgets/finance_card.dart';
import '../widgets/progress_track.dart';
import '../widgets/section_title.dart';
import '../widgets/state_panel.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/user_avatar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    this.repository,
    this.now,
    this.clock,
    this.displayName,
    super.key,
  });
  final FinanceRepository? repository;
  final DateTime? now;
  final DateTime Function()? clock;
  final String? displayName;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _dayTimer;
  DateTime get _currentTime =>
      widget.clock?.call() ?? widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _scheduleNextDay();
  }

  void _scheduleNextDay() {
    if (widget.now != null && widget.clock == null) return;
    final time = _currentTime;
    final midnight = DateTime(time.year, time.month, time.day + 1);
    _dayTimer = Timer(midnight.difference(time), () {
      if (!mounted) return;
      setState(() {});
      _scheduleNextDay();
    });
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    super.dispose();
  }

  late final FinanceRepository _repository =
      widget.repository ?? AuthScope.finance(context);
  late Stream<FinanceTransactionSnapshot> _transactions = _repository
      .watchTransactionsWithSource();
  late Stream<List<FinanceBudget>> _budgets = _repository.watchBudgets();

  void _retry() => setState(() {
    _transactions = _repository.watchTransactionsWithSource();
    _budgets = _repository.watchBudgets();
  });

  Future<void> _openTransaction(String id) async {
    final deleted = await Navigator.pushNamed(
      context,
      AppRoutes.transactionDetail,
      arguments: id,
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã xóa giao dịch.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name =
        (widget.displayName ?? AuthScope.watch(context).currentUser?.fullName)
            ?.trim();
    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<FinanceTransactionSnapshot>(
          stream: _transactions,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: StatePanel(type: StatePanelType.error, onAction: _retry),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data!.items;
            final now = _currentTime;
            final summary = summarizeHome(items, const [], now);
            return RefreshIndicator(
              onRefresh: _repository.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, dockClearance),
                children: [
                  // Luôn chiếm một vị trí trong danh sách: nếu không, khi banner
                  // biến mất, StreamBuilder ngân sách bên dưới bị tạo lại.
                  Column(
                    children: [
                      if (snapshot.data!.syncState != SyncState.synced) ...[
                        CacheStatusBanner(snapshot.data!.syncState),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                  _Greeting(name: name ?? '', now: now),
                  const SizedBox(height: 16),
                  BalanceHero(
                    balance: summary.balance,
                    income: summary.monthIncome,
                    expense: summary.monthExpense,
                  ),
                  const SizedBox(height: 16),
                  SectionTitle(
                    title: 'Ngân sách tháng này',
                    actionLabel: 'Chi tiết',
                    onAction: () =>
                        Navigator.pushNamed(context, AppRoutes.budgets),
                  ),
                  const SizedBox(height: 4),
                  StreamBuilder<List<FinanceBudget>>(
                    stream: _budgets,
                    builder: (context, budgetSnapshot) {
                      if (budgetSnapshot.hasError) {
                        return _ActionCard(
                          icon: Icons.refresh_rounded,
                          label: 'Không thể tải ngân sách. Thử lại',
                          onTap: _retry,
                        );
                      }
                      if (!budgetSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final current = budgetSnapshot.data!
                          .where((item) => item.month == monthKey(now))
                          .toList();
                      if (current.isEmpty) {
                        return _ActionCard(
                          icon: Icons.add_rounded,
                          label: 'Tạo ngân sách tháng này',
                          onTap: () =>
                              Navigator.pushNamed(context, AppRoutes.budgets),
                        );
                      }
                      final budgetSummary = summarizeHome(items, current, now);
                      return _BudgetOverview(
                        spent: budgetSummary.budgetSpent,
                        limit: budgetSummary.budgetLimit,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  SectionTitle(
                    title: 'Giao dịch gần đây',
                    actionLabel: items.isEmpty ? null : 'Xem tất cả',
                    onAction: () => AppTab.transactions.open(context),
                  ),
                  const SizedBox(height: 4),
                  if (items.isEmpty)
                    _ActionCard(
                      icon: Icons.add_rounded,
                      label: 'Hãy thêm giao dịch đầu tiên',
                      onTap: () => openAddTransaction(context),
                    )
                  else
                    TransactionGroup(
                      transactions: items.take(5).toList(),
                      onTap: _openTransaction,
                    ),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const AppDock(current: AppTab.home),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.now});

  final String name;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final givenName = givenNameOf(name);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatWeekday(now), style: text.bodySmall),
              Text(
                givenName.isEmpty ? 'Xin chào!' : 'Xin chào, $givenName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.headlineMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Mở cài đặt',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => AppTab.settings.open(context),
            child: UserAvatar(name: name),
          ),
        ),
      ],
    );
  }
}

class _BudgetOverview extends StatelessWidget {
  const _BudgetOverview({required this.spent, required this.limit});

  final int spent;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = AppPalette.of(context);
    final status = budgetStatus(spent, limit);
    final color = palette.budgetText(status);
    final remaining = spent > limit
        ? 'Đã vượt ${formatVnd(spent - limit)}'
        : spent == limit
        ? 'Đã dùng hết ngân sách'
        : 'Còn ${formatVnd(limit - spent)}';
    return FinanceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  remaining,
                  style: text.titleMedium?.copyWith(
                    color: spent >= limit ? color : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${spent * 100 ~/ limit}%',
                style: text.labelLarge?.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProgressTrack(
            value: spent / limit,
            color: palette.budgetFill(status),
          ),
          const SizedBox(height: 10),
          Text(
            'Đã dùng ${formatVnd(spent)} / ${formatVnd(limit)}',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Hàng mời thao tác khi một mục còn trống.
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return FinanceCard.list(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(icon, color: primary),
        title: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: primary),
        ),
      ),
    );
  }
}
