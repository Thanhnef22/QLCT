import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../auth/auth_service.dart';
import '../data/sync_engine.dart';
import '../finance/finance_format.dart';
import '../finance/finance_repository.dart';
import '../finance/finance_statistics.dart';
import '../finance/finance_visuals.dart';
import '../widgets/app_dock.dart';
import '../widgets/app_header.dart';
import '../widgets/cache_status_banner.dart';
import '../widgets/finance_card.dart';
import '../widgets/money_text.dart';
import '../widgets/progress_track.dart';
import '../widgets/report_charts.dart';
import '../widgets/section_title.dart';
import '../widgets/segmented_pill.dart';
import '../widgets/state_panel.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({this.repository, this.now, this.clock, super.key});

  final FinanceRepository? repository;
  final DateTime? now;
  final DateTime Function()? clock;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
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
  ReportPeriod _period = ReportPeriod.month;

  void _retry() =>
      setState(() => _transactions = _repository.watchTransactionsWithSource());

  void _export() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Tính năng xuất báo cáo sẽ được hoàn thiện sau.'),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    appBar: tabAppBar(
      context,
      'Báo cáo',
      action: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          backgroundColor: AppPalette.of(context).actionWash,
          foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
        onPressed: _export,
        icon: const Icon(Icons.ios_share_rounded, size: 18),
        label: const Text('Xuất báo cáo'),
      ),
    ),
    body: StreamBuilder<FinanceTransactionSnapshot>(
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
        final transactions = snapshot.data!.items;
        final now = _currentTime;
        final report = summarizeReport(transactions, _period, now);
        final comparison = compareCurrentMonth(transactions, now);
        final range = reportRange(_period, now);
        final colors = Theme.of(context).colorScheme;
        final palette = AppPalette.of(context);
        final text = Theme.of(context).textTheme;

        return RefreshIndicator(
          onRefresh: _repository.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, dockClearance),
            children: [
              if (snapshot.data!.syncState != SyncState.synced) ...[
                CacheStatusBanner(snapshot.data!.syncState),
                const SizedBox(height: 16),
              ],
              SegmentedPill<ReportPeriod>(
                options: const {
                  ReportPeriod.week: 'Tuần',
                  ReportPeriod.month: 'Tháng',
                  ReportPeriod.year: 'Năm',
                },
                selected: _period,
                onSelected: (value) => setState(() => _period = value),
              ),
              const SizedBox(height: 12),
              Text(
                '${formatDate(range.start)} – ${formatDate(DateTime(range.endExclusive.year, range.endExclusive.month, range.endExclusive.day - 1))}',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FinanceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tổng chi tiêu', style: text.bodyMedium),
                    const SizedBox(height: 2),
                    MoneyText(report.expense, style: text.headlineLarge),
                    const SizedBox(height: 16),
                    _ComparisonBar(
                      label: 'Thu nhập',
                      amount: report.income,
                      maximum: _max(report.income, report.expense),
                      color: palette.incomeFill,
                    ),
                    const SizedBox(height: 12),
                    _ComparisonBar(
                      label: 'Chi tiêu',
                      amount: report.expense,
                      maximum: _max(report.income, report.expense),
                      color: palette.expenseFill,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Tiết kiệm', style: text.bodyMedium),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              formatVnd(report.savings),
                              style: text.titleMedium?.copyWith(
                                color: report.savings < 0
                                    ? palette.expense
                                    : palette.income,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (report.income == 0 && report.expense == 0)
                const FinanceCard(child: Text('Chưa đủ dữ liệu để tạo báo cáo'))
              else if (report.expense == 0)
                const FinanceCard(
                  child: Text(
                    'Chưa có chi tiêu trong khoảng này để vẽ biểu đồ.',
                  ),
                )
              else ...[
                const SectionTitle(title: 'Phân bổ chi tiêu'),
                const SizedBox(height: 4),
                FinanceCard(
                  child: Column(
                    children: [
                      CategoryBar(
                        categories: report.categories,
                        total: report.expense,
                      ),
                      const SizedBox(height: 14),
                      for (final category in report.categories)
                        _CategoryRow(category: category, total: report.expense),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionTitle(title: 'Xu hướng chi tiêu'),
                const SizedBox(height: 4),
                FinanceCard(
                  child: Column(
                    children: [
                      ReportTrendChart(points: report.trend, now: now),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _trendLabel(report.trend.first.start, _period),
                            style: text.bodySmall,
                          ),
                          Text(
                            _trendLabel(report.trend.last.start, _period),
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                      ExpansionTile(
                        title: const Text('Chi tiết xu hướng'),
                        tilePadding: EdgeInsets.zero,
                        shape: const Border(),
                        collapsedShape: const Border(),
                        children: [
                          for (final point in report.trend)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${_trendLabel(point.start, _period)} • ${formatVnd(point.expense)}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const SectionTitle(title: 'So sánh với tháng trước'),
              const SizedBox(height: 4),
              FinanceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _comparisonLabel(comparison),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _ComparisonBar(
                      label: 'Tháng này',
                      amount: comparison.currentExpense,
                      maximum: _barMaximum(comparison),
                      color: colors.onSurface,
                    ),
                    const SizedBox(height: 14),
                    _ComparisonBar(
                      label: 'Tháng trước',
                      amount: comparison.previousExpense,
                      maximum: _barMaximum(comparison),
                      color: colors.outline,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
    bottomNavigationBar: const AppDock(current: AppTab.reports),
  );
}

String _trendLabel(DateTime date, ReportPeriod period) =>
    period == ReportPeriod.year
    ? 'Tháng ${date.month}'
    : '${date.day}/${date.month}';

int _max(int a, int b) => a > b ? a : b;

int _barMaximum(MonthComparison comparison) =>
    _max(comparison.currentExpense, comparison.previousExpense);

String _comparisonLabel(MonthComparison comparison) {
  if (comparison.previousExpense == 0) {
    return comparison.currentExpense == 0
        ? 'Chưa có chi tiêu trong hai tháng'
        : 'Chưa có dữ liệu tháng trước để so sánh';
  }
  final change = comparison.changePercent!;
  if (comparison.currentExpense == comparison.previousExpense) {
    return 'Chi tiêu không đổi so với tháng trước';
  }
  if (change.abs() < 0.05) {
    return '${comparison.currentExpense > comparison.previousExpense ? 'Tăng' : 'Giảm'} dưới 0,1% so với tháng trước';
  }
  final amount = change.abs().toStringAsFixed(1).replaceAll('.', ',');
  return '${change > 0 ? 'Tăng' : 'Giảm'} $amount% so với tháng trước';
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.total});

  final CategoryExpense category;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: financeColor(category.color),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              category.name,
              style: text.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(formatVnd(category.amount), style: text.labelLarge),
            ),
          ),
          SizedBox(
            width: 48,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '${(category.amount * 100 / total).round()}%',
                style: text.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonBar extends StatelessWidget {
  const _ComparisonBar({
    required this.label,
    required this.amount,
    required this.maximum,
    required this.color,
  });

  final String label;
  final int amount;
  final int maximum;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: text.bodyMedium)),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(formatVnd(amount), style: text.labelLarge),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ProgressTrack(value: maximum == 0 ? 0 : amount / maximum, color: color),
      ],
    );
  }
}
