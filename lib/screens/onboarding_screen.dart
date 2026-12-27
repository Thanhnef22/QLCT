import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../app/app_theme.dart';
import '../widgets/balance_hero.dart';
import '../widgets/category_avatar.dart';
import '../widgets/finance_card.dart';
import '../widgets/progress_track.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    _Slide(
      title: 'Biết ngay dư hay hụt',
      description: 'Chiếc cân nghiêng về phía nặng hơn.',
      preview: BalanceHero(
        balance: 18650000,
        income: 12400000,
        expense: 7280000,
      ),
    ),
    _Slide(
      title: 'Ghi mọi khoản thu chi',
      description: 'Nhập số tiền, chọn danh mục là xong.',
      preview: _LedgerPreview(),
    ),
    _Slide(
      title: 'Đặt giới hạn cho từng danh mục',
      description: 'Luôn biết mình còn được tiêu bao nhiêu.',
      preview: _BudgetPreview(),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openLogin() => Navigator.pushReplacementNamed(context, AppRoutes.login);

  void _next() {
    if (_page == _slides.length - 1) {
      _openLogin();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_page + 1);
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _openLogin,
                  child: const Text('Bỏ qua'),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (value) => setState(() => _page = value),
                  children: _slides,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  for (var index = 0; index < _slides.length; index++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      width: index == _page ? 24 : 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: index == _page
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _next,
                child: Text(
                  _page == _slides.length - 1 ? 'Bắt đầu' : 'Tiếp tục',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.title,
    required this.description,
    required this.preview,
  });

  final String title;
  final String description;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ExcludeSemantics(
                child: SizedBox(width: 312, child: preview),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          description,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LedgerPreview extends StatelessWidget {
  const _LedgerPreview();

  static const _rows = [
    ('restaurant', '#FF796B', 'Ăn uống', '-85.000 ₫'),
    ('directions_car', '#F5B84B', 'Di chuyển', '-32.000 ₫'),
    ('payments', '#18B892', 'Lương', '+12.400.000 ₫'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FinanceCard.list(
      child: Column(
        children: [
          for (final (index, row) in _rows.indexed) ...[
            if (index > 0) const Divider(indent: 74, endIndent: 16),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CategoryAvatar(icon: row.$1, color: row.$2),
                  const SizedBox(width: 12),
                  Expanded(child: Text(row.$3, style: text.titleMedium)),
                  Text(
                    row.$4,
                    style: text.labelLarge?.copyWith(
                      color: row.$4.startsWith('+')
                          ? AppPalette.of(context).income
                          : AppPalette.of(context).expense,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BudgetPreview extends StatelessWidget {
  const _BudgetPreview();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = AppPalette.of(context);
    final rows = [
      ('Ăn uống', 'Còn 1.260.000 ₫', .58, palette.incomeFill),
      ('Mua sắm', 'Còn 140.000 ₫', .86, palette.warningFill),
      ('Giải trí', 'Đã vượt 75.000 ₫', 1.0, palette.expenseFill),
    ];
    return FinanceCard(
      child: Column(
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text(row.$1, style: text.titleMedium)),
                Text(row.$2, style: text.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            ProgressTrack(value: row.$3, color: row.$4),
          ],
        ],
      ),
    );
  }
}
