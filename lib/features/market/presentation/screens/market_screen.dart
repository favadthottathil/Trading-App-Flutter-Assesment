import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';
import 'package:trading_app/features/market/presentation/widgets/market_stock_row.dart';

class MarketScreen extends StatelessWidget {
  const MarketScreen({
    super.key,
    this.onStockTap,
  });

  static const List<int> _supportedRates = <int>[5, 10, 20];

  final void Function(String symbol)? onStockTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: _LiveFeedBadge(),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          const _TickRateSelectorBar(supportedRates: _supportedRates),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: kMarketStocks.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const Divider(height: 1),
              itemBuilder: (BuildContext context, int index) {
                final StockMetadata stock = kMarketStocks[index];
                return MarketStockRow(
                  key: ValueKey<String>('market_row_${stock.symbol}'),
                  symbol: stock.symbol,
                  metadata: stock,
                  onTap: onStockTap == null
                      ? null
                      : () => onStockTap!(stock.symbol),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveFeedBadge extends StatelessWidget {
  const _LiveFeedBadge();

  @override
  Widget build(BuildContext context) {
    final TradingColors colors = AppTheme.colorsOf(context);
    final ThemeData theme = Theme.of(context);

    return BlocSelector<MarketBloc, MarketState, bool>(
      selector: (MarketState state) => state.isStreaming,
      builder: (BuildContext context, bool isStreaming) {
        final Color badgeColor = isStreaming ? colors.gain : colors.neutral;
        final String label = isStreaming ? 'LIVE' : 'PAUSED';
        return Container(
          key: const ValueKey<String>('live_feed_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TickRateSelectorBar extends StatelessWidget {
  const _TickRateSelectorBar({required this.supportedRates});

  final List<int> supportedRates;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: colors.surfaceElevated,
      child: BlocSelector<MarketBloc, MarketState, int>(
        selector: (MarketState state) => state.ticksPerSecondPerStock,
        builder: (BuildContext context, int activeRate) {
          final int totalRate = activeRate * kMarketStocks.length;
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Feed Rate',
                    style: theme.textTheme.labelLarge,
                  ),
                  Text(
                    '$totalRate ticks/sec total',
                    style: theme.textTheme.labelSmall?.merge(
                      AppTheme.tabularNumberStyle,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: supportedRates.map((int rate) {
                  final bool isSelected = rate == activeRate;
                  return ChoiceChip(
                    key: ValueKey<String>('tick_rate_$rate'),
                    label: Text('$rate/s'),
                    selected: isSelected,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) {
                      context
                          .read<MarketBloc>()
                          .add(MarketTickRateChanged(rate));
                    },
                  );
                }).toList(growable: false),
              ),
            ],
          );
        },
      ),
    );
  }
}
