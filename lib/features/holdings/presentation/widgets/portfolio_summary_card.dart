import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/portfolio_summary.dart';

class PortfolioSummaryCard extends StatelessWidget {
  const PortfolioSummaryCard({
    super.key,
    required this.summary,
    this.onBuildDebug,
  });

  final PortfolioSummary summary;

  @visibleForTesting
  final VoidCallback? onBuildDebug;

  @override
  Widget build(BuildContext context) {
    onBuildDebug?.call();

    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    final Color pnlColor;
    if (summary.totalPnlPaise > 0) {
      pnlColor = colors.gain;
    } else if (summary.totalPnlPaise < 0) {
      pnlColor = colors.loss;
    } else {
      pnlColor = colors.neutral;
    }

    return Container(
      key: const ValueKey<String>('portfolio_summary_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                'Total P&L',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.textTheme.bodySmall?.color,
                ),
              ),
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      DecimalMath.formatRupees(
                        summary.totalPnlPaise,
                        withSign: true,
                      ),
                      key: const ValueKey<String>('summary_pnl_value'),
                      style: theme.textTheme.titleLarge
                          ?.copyWith(color: pnlColor)
                          .merge(AppTheme.tabularNumberStyle),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: pnlColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        DecimalMath.formatPercent(
                          summary.totalPnlPercentHundredths,
                          withSign: true,
                        ),
                        key: const ValueKey<String>('summary_pnl_percent'),
                        style: theme.textTheme.labelMedium
                            ?.copyWith(
                              color: pnlColor,
                              fontWeight: FontWeight.w700,
                            )
                            .merge(AppTheme.tabularNumberStyle),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Invested',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DecimalMath.formatRupees(summary.totalInvestedPaise),
                      key: const ValueKey<String>('summary_invested_value'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium
                          ?.merge(AppTheme.tabularNumberStyle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      'Current Value',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DecimalMath.formatRupees(summary.totalCurrentValuePaise),
                      key: const ValueKey<String>('summary_current_value'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium
                          ?.merge(AppTheme.tabularNumberStyle),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
