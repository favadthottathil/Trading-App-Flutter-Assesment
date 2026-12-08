import 'package:equatable/equatable.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/domain/entities/portfolio_summary.dart';

enum HoldingsSortField {
  pnl,
  symbol,
  currentValue,
}

enum SortDirection {
  ascending,
  descending,
}

enum HoldingsStatus {
  initial,
  loaded,
}

class HoldingsState extends Equatable {
  const HoldingsState({
    this.status = HoldingsStatus.initial,
    this.valuationsBySymbol = const <String, HoldingValuation>{},
    this.sortedSymbols = const <String>[],
    this.summary = const PortfolioSummary.empty(),
    this.sortField = HoldingsSortField.pnl,
    this.sortDirection = SortDirection.descending,
  });

  final HoldingsStatus status;
  final Map<String, HoldingValuation> valuationsBySymbol;
  final List<String> sortedSymbols;
  final PortfolioSummary summary;
  final HoldingsSortField sortField;
  final SortDirection sortDirection;

  HoldingValuation? valuationFor(String symbol) => valuationsBySymbol[symbol];

  HoldingsState copyWith({
    HoldingsStatus? status,
    Map<String, HoldingValuation>? valuationsBySymbol,
    List<String>? sortedSymbols,
    PortfolioSummary? summary,
    HoldingsSortField? sortField,
    SortDirection? sortDirection,
  }) {
    return HoldingsState(
      status: status ?? this.status,
      valuationsBySymbol: valuationsBySymbol ?? this.valuationsBySymbol,
      sortedSymbols: sortedSymbols ?? this.sortedSymbols,
      summary: summary ?? this.summary,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        valuationsBySymbol,
        sortedSymbols,
        summary,
        sortField,
        sortDirection,
      ];
}
