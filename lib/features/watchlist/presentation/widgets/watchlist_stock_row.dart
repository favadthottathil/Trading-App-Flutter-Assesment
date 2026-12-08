import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';
import 'package:trading_app/features/market/presentation/widgets/price_flash_cell.dart';

class WatchlistStockRow extends StatelessWidget {
  const WatchlistStockRow({
    super.key,
    required this.watchlistId,
    required this.symbol,
    this.onTap,
    this.onRemove,
    this.dragIndex,
    this.onStaticCellBuild,
    this.onDynamicCellBuild,
  });

  final String watchlistId;
  final String symbol;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final int? dragIndex;
  @visibleForTesting
  final VoidCallback? onStaticCellBuild;
  @visibleForTesting
  final VoidCallback? onDynamicCellBuild;

  @override
  Widget build(BuildContext context) {
    final StockMetadata? metadata = kMarketStockBySymbol[symbol];
    final String companyName = metadata?.companyName ?? symbol;
    final int initialPricePaise = metadata?.initialPricePaise ?? 0;
    final TradingColors colors = AppTheme.colorsOf(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(color: colors.border),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                if (dragIndex != null) ...<Widget>[
                  ReorderableDragStartListener(
                    key: ValueKey<String>(
                      'watchlist_drag_${watchlistId}_$symbol',
                    ),
                    index: dragIndex!,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.drag_handle,
                        size: 20,
                        color: colors.neutral,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: _StaticWatchlistIdentityCell(
                    symbol: symbol,
                    companyName: companyName,
                    onBuildDebug: onStaticCellBuild,
                  ),
                ),
                const SizedBox(width: 8),
                BlocSelector<MarketBloc, MarketState, StockQuote?>(
                  selector: (MarketState state) => state.quotes[symbol],
                  builder: (BuildContext context, StockQuote? quote) {
                    final StockQuote effectiveQuote = quote ??
                        StockQuote(
                          symbol: symbol,
                          companyName: companyName,
                          ltpPaise: initialPricePaise,
                          previousClosePaise: initialPricePaise,
                          lastTickDirection: PriceDirection.unchanged,
                          tickSequence: 0,
                          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
                        );
                    return PriceFlashCell(
                      quote: effectiveQuote,
                      onBuildDebug: onDynamicCellBuild,
                    );
                  },
                ),
                if (onRemove != null) ...<Widget>[
                  const SizedBox(width: 4),
                  IconButton(
                    key: ValueKey<String>(
                      'watchlist_remove_${watchlistId}_$symbol',
                    ),
                    icon: Icon(
                      Icons.close,
                      size: 18,
                      color: colors.neutral,
                    ),
                    tooltip: 'Remove $symbol',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onRemove,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StaticWatchlistIdentityCell extends StatelessWidget {
  const _StaticWatchlistIdentityCell({
    required this.symbol,
    required this.companyName,
    this.onBuildDebug,
  });

  final String symbol;
  final String companyName;
  final VoidCallback? onBuildDebug;

  @override
  Widget build(BuildContext context) {
    onBuildDebug?.call();

    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);
    final String badgeText =
        symbol.length >= 2 ? symbol.substring(0, 2) : symbol;

    return Row(
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.border),
          ),
          child: Text(
            badgeText,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      symbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.neutral.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'NSE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                companyName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
