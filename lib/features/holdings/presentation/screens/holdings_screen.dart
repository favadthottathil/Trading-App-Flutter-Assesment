import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/domain/entities/portfolio_summary.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:trading_app/features/holdings/presentation/widgets/holding_row.dart';
import 'package:trading_app/features/holdings/presentation/widgets/portfolio_summary_card.dart';

class HoldingsScreen extends StatelessWidget {
  const HoldingsScreen({
    super.key,
    this.onHoldingTap,
  });

  final void Function(String symbol)? onHoldingTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: BlocSelector<HoldingsBloc, HoldingsState, PortfolioSummary>(
              selector: (HoldingsState state) => state.summary,
              builder: (BuildContext context, PortfolioSummary summary) {
                return PortfolioSummaryCard(summary: summary);
              },
            ),
          ),
          const _HoldingsSortBar(),
          const Divider(height: 1),
          Expanded(
            child: BlocBuilder<HoldingsBloc, HoldingsState>(
              buildWhen: (HoldingsState previous, HoldingsState current) =>
                  !listEquals(previous.sortedSymbols, current.sortedSymbols),
              builder: (BuildContext context, HoldingsState state) {
                if (state.sortedSymbols.isEmpty) {
                  return const _HoldingsEmptyState();
                }

                return ListView.builder(
                  itemCount: state.sortedSymbols.length,
                  itemBuilder: (BuildContext context, int index) {
                    final String symbol = state.sortedSymbols[index];
                    return BlocSelector<HoldingsBloc, HoldingsState,
                        HoldingValuation?>(
                      key: ValueKey<String>('holding_row_$symbol'),
                      selector: (HoldingsState s) =>
                          s.valuationsBySymbol[symbol],
                      builder: (
                        BuildContext context,
                        HoldingValuation? valuation,
                      ) {
                        if (valuation == null) {
                          return const SizedBox.shrink();
                        }
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            HoldingRow(
                              valuation: valuation,
                              onTap: onHoldingTap == null
                                  ? null
                                  : () => onHoldingTap!(symbol),
                            ),
                            const Divider(height: 1),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HoldingsSortBar extends StatelessWidget {
  const _HoldingsSortBar();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: colors.surfaceElevated,
      child: BlocSelector<HoldingsBloc, HoldingsState,
          ({HoldingsSortField field, SortDirection direction})>(
        selector: (HoldingsState state) =>
            (field: state.sortField, direction: state.sortDirection),
        builder: (
          BuildContext context,
          ({HoldingsSortField field, SortDirection direction}) sort,
        ) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Sort by',
                style: theme.textTheme.labelLarge,
              ),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  _SortChip(
                    key: const ValueKey<String>('holdings_sort_pnl'),
                    label: 'P&L',
                    field: HoldingsSortField.pnl,
                    activeField: sort.field,
                    direction: sort.direction,
                  ),
                  _SortChip(
                    key: const ValueKey<String>('holdings_sort_symbol'),
                    label: 'Symbol',
                    field: HoldingsSortField.symbol,
                    activeField: sort.field,
                    direction: sort.direction,
                  ),
                  _SortChip(
                    key: const ValueKey<String>('holdings_sort_currentValue'),
                    label: 'Value',
                    field: HoldingsSortField.currentValue,
                    activeField: sort.field,
                    direction: sort.direction,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    super.key,
    required this.label,
    required this.field,
    required this.activeField,
    required this.direction,
  });

  final String label;
  final HoldingsSortField field;
  final HoldingsSortField activeField;
  final SortDirection direction;

  @override
  Widget build(BuildContext context) {
    final bool isSelected = field == activeField;
    final IconData directionIcon = direction == SortDirection.ascending
        ? Icons.arrow_upward
        : Icons.arrow_downward;

    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label),
          if (isSelected) ...<Widget>[
            const SizedBox(width: 4),
            Icon(
              directionIcon,
              size: 14,
            ),
          ],
        ],
      ),
      selected: isSelected,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (_) {
        context.read<HoldingsBloc>().add(HoldingsSortChanged(field));
      },
    );
  }
}

class _HoldingsEmptyState extends StatelessWidget {
  const _HoldingsEmptyState();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Center(
      key: const ValueKey<String>('holdings_empty_state'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.pie_chart_outline_rounded,
              size: 48,
              color: colors.neutral,
            ),
            const SizedBox(height: 12),
            Text(
              'No holdings yet',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Buy stocks from the Markets tab to build your portfolio.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
