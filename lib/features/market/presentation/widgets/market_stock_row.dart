import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';
import 'package:trading_app/features/market/presentation/widgets/price_flash_cell.dart';

class MarketStockRow extends StatelessWidget {
  const MarketStockRow({
    super.key,
    required this.symbol,
    this.metadata,
    this.onTap,
    this.onStaticCellBuild,
    this.onDynamicCellBuild,
  });

  final String symbol;
  final StockMetadata? metadata;
  final VoidCallback? onTap;
  @visibleForTesting
  final VoidCallback? onStaticCellBuild;
  @visibleForTesting
  final VoidCallback? onDynamicCellBuild;

  @override
  Widget build(BuildContext context) {
    final StockMetadata? resolved = metadata ?? kMarketStockBySymbol[symbol];
    final String companyName = resolved?.companyName ?? symbol;
    final int initialPricePaise = resolved?.initialPricePaise ?? 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _StaticStockIdentityCell(
                  symbol: symbol,
                  companyName: companyName,
                  onBuildDebug: onStaticCellBuild,
                ),
              ),
              const SizedBox(width: 12),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _StaticStockIdentityCell extends StatelessWidget {
  const _StaticStockIdentityCell({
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
          width: 38,
          height: 38,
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
        const SizedBox(width: 12),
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
