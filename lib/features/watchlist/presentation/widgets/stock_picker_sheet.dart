import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';

Future<void> showStockPickerSheet(
  BuildContext context, {
  required Set<String> existingSymbols,
  required ValueChanged<String> onStockSelected,
}) {
  MarketBloc? marketBloc;
  try {
    marketBloc = context.read<MarketBloc>();
  } catch (_) {
    marketBloc = null;
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      final Widget sheet = StockPickerSheet(
        existingSymbols: existingSymbols,
        onStockSelected: onStockSelected,
      );
      if (marketBloc != null) {
        return BlocProvider<MarketBloc>.value(
          value: marketBloc,
          child: sheet,
        );
      }
      return sheet;
    },
  );
}

class StockPickerSheet extends StatelessWidget {
  const StockPickerSheet({
    super.key,
    required this.existingSymbols,
    required this.onStockSelected,
  });

  final Set<String> existingSymbols;
  final ValueChanged<String> onStockSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scrollController) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Add Stock',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Select from ${kMarketStocks.length} NSE stocks',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('stock_picker_close_button'),
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: kMarketStocks.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  final StockMetadata stock = kMarketStocks[index];
                  final bool isAdded = existingSymbols.contains(stock.symbol);

                  return ListTile(
                    key: ValueKey<String>('stock_picker_item_${stock.symbol}'),
                    enabled: !isAdded,
                    onTap: isAdded
                        ? null
                        : () {
                            onStockSelected(stock.symbol);
                            Navigator.of(context).maybePop();
                          },
                    leading: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: isAdded ? 0.05 : 0.10,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        stock.symbol.length >= 2
                            ? stock.symbol.substring(0, 2)
                            : stock.symbol,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: isAdded
                              ? colors.neutral
                              : theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      stock.symbol,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isAdded ? colors.neutral : null,
                      ),
                    ),
                    subtitle: Text(
                      stock.companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _PickerPriceText(stock: stock),
                        const SizedBox(width: 10),
                        if (isAdded)
                          Chip(
                            key: ValueKey<String>(
                              'stock_picker_added_${stock.symbol}',
                            ),
                            label: const Text('Added'),
                            avatar: const Icon(Icons.check, size: 16),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          )
                        else
                          Icon(
                            Icons.add_circle_outline,
                            color: theme.colorScheme.primary,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PickerPriceText extends StatelessWidget {
  const _PickerPriceText({required this.stock});

  final StockMetadata stock;

  @override
  Widget build(BuildContext context) {
    MarketBloc? marketBloc;
    try {
      marketBloc = context.read<MarketBloc>();
    } catch (_) {
      marketBloc = null;
    }

    final ThemeData theme = Theme.of(context);
    if (marketBloc == null) {
      return Text(
        DecimalMath.formatRupees(stock.initialPricePaise),
        style: (theme.textTheme.labelLarge ?? const TextStyle()).merge(
          AppTheme.tabularNumberStyle,
        ),
      );
    }

    return BlocSelector<MarketBloc, MarketState, int>(
      selector: (MarketState state) {
        final StockQuote? quote = state.quotes[stock.symbol];
        return quote?.ltpPaise ?? stock.initialPricePaise;
      },
      builder: (BuildContext context, int ltpPaise) {
        return Text(
          DecimalMath.formatRupees(ltpPaise),
          style: (theme.textTheme.labelLarge ?? const TextStyle()).merge(
            AppTheme.tabularNumberStyle,
          ),
        );
      },
    );
  }
}
