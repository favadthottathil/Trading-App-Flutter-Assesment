import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';

class HoldingRow extends StatelessWidget {
  const HoldingRow({
    super.key,
    required this.valuation,
    this.onTap,
    this.onBuildDebug,
  });

  final HoldingValuation valuation;
  final VoidCallback? onTap;

  @visibleForTesting
  final VoidCallback? onBuildDebug;

  @override
  Widget build(BuildContext context) {
    onBuildDebug?.call();

    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    final Color pnlColor;
    if (valuation.pnlPaise > 0) {
      pnlColor = colors.gain;
    } else if (valuation.pnlPaise < 0) {
      pnlColor = colors.loss;
    } else {
      pnlColor = colors.neutral;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          valuation.symbol,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          valuation.companyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        DecimalMath.formatRupees(valuation.currentValuePaise),
                        key: ValueKey<String>(
                          'holding_current_${valuation.symbol}',
                        ),
                        style: theme.textTheme.titleMedium
                            ?.merge(AppTheme.tabularNumberStyle),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            DecimalMath.formatRupees(
                              valuation.pnlPaise,
                              withSign: true,
                            ),
                            key: ValueKey<String>(
                              'holding_pnl_${valuation.symbol}',
                            ),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(
                                  color: pnlColor,
                                  fontWeight: FontWeight.w600,
                                )
                                .merge(AppTheme.tabularNumberStyle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            DecimalMath.formatPercent(
                              valuation.pnlPercentHundredths,
                              withSign: true,
                            ),
                            key: ValueKey<String>(
                              'holding_pnl_pct_${valuation.symbol}',
                            ),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(
                                  color: pnlColor,
                                  fontWeight: FontWeight.w600,
                                )
                                .merge(AppTheme.tabularNumberStyle),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${valuation.quantity} Qty · Avg ${DecimalMath.formatRupees(valuation.avgCostPaise)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall
                          ?.merge(AppTheme.tabularNumberStyle),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'LTP ${DecimalMath.formatRupees(valuation.ltpPaise)}',
                    key: ValueKey<String>('holding_ltp_${valuation.symbol}'),
                    style: theme.textTheme.labelSmall
                        ?.merge(AppTheme.tabularNumberStyle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
