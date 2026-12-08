import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/domain/entities/portfolio_summary.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';

class HoldingsBloc extends Bloc<HoldingsEvent, HoldingsState> {
  HoldingsBloc({
    required HoldingsRepository holdingsRepository,
    required MarketRepository marketRepository,
  })  : _holdingsRepository = holdingsRepository,
        _marketRepository = marketRepository,
        super(const HoldingsState()) {
    on<HoldingsEvent>(
      _onEvent,
      transformer: sequential<HoldingsEvent>(),
    );
  }

  final HoldingsRepository _holdingsRepository;
  final MarketRepository _marketRepository;

  StreamSubscription<List<Holding>>? _holdingsSubscription;
  StreamSubscription<Map<String, StockQuote>>? _quotesSubscription;

  List<Holding> _latestHoldings = const <Holding>[];
  Map<String, StockQuote> _latestQuotes = const <String, StockQuote>{};

  Future<void> _onEvent(
    HoldingsEvent event,
    Emitter<HoldingsState> emit,
  ) async {
    switch (event) {
      case HoldingsStarted():
        await _onStarted(emit);
      case HoldingsSortChanged():
        _onSortChanged(event, emit);
      case HoldingsSnapshotUpdated():
        _onSnapshotUpdated(event, emit);
      case HoldingsQuotesUpdated():
        _onQuotesUpdated(event, emit);
    }
  }

  Future<void> _onStarted(Emitter<HoldingsState> emit) async {
    await _holdingsSubscription?.cancel();
    await _quotesSubscription?.cancel();

    _holdingsSubscription = _holdingsRepository.watchHoldings().listen(
      (List<Holding> holdings) {
        if (!isClosed) {
          add(HoldingsSnapshotUpdated(holdings));
        }
      },
    );

    _quotesSubscription = _marketRepository.quotesStream.listen(
      (Map<String, StockQuote> quotes) {
        if (!isClosed) {
          add(HoldingsQuotesUpdated(quotes));
        }
      },
    );

    _latestQuotes = Map<String, StockQuote>.of(_marketRepository.currentQuotes);
    final List<Holding> initialHoldings =
        await _holdingsRepository.loadHoldings();
    _latestHoldings = List<Holding>.unmodifiable(initialHoldings);

    _recomputeAndEmit(emit, status: HoldingsStatus.loaded);
  }

  void _onSortChanged(
    HoldingsSortChanged event,
    Emitter<HoldingsState> emit,
  ) {
    final SortDirection nextDirection;
    if (event.direction != null) {
      nextDirection = event.direction!;
    } else if (event.field == state.sortField) {
      nextDirection = state.sortDirection == SortDirection.ascending
          ? SortDirection.descending
          : SortDirection.ascending;
    } else {
      nextDirection = _defaultDirectionFor(event.field);
    }

    _recomputeAndEmit(
      emit,
      sortField: event.field,
      sortDirection: nextDirection,
    );
  }

  void _onSnapshotUpdated(
    HoldingsSnapshotUpdated event,
    Emitter<HoldingsState> emit,
  ) {
    _latestHoldings = List<Holding>.unmodifiable(event.holdings);
    _recomputeAndEmit(emit, status: HoldingsStatus.loaded);
  }

  void _onQuotesUpdated(
    HoldingsQuotesUpdated event,
    Emitter<HoldingsState> emit,
  ) {
    _latestQuotes = Map<String, StockQuote>.of(event.quotes);
    _recomputeAndEmit(emit);
  }

  void _recomputeAndEmit(
    Emitter<HoldingsState> emit, {
    HoldingsStatus? status,
    HoldingsSortField? sortField,
    SortDirection? sortDirection,
  }) {
    final HoldingsSortField effectiveField = sortField ?? state.sortField;
    final SortDirection effectiveDirection =
        sortDirection ?? state.sortDirection;

    final List<HoldingValuation> valuations = <HoldingValuation>[];
    for (final Holding holding in _latestHoldings) {
      final StockQuote? quote = _latestQuotes[holding.symbol];
      final StockMetadata? metadata = kMarketStockBySymbol[holding.symbol];
      final String companyName =
          quote?.companyName ?? metadata?.companyName ?? holding.symbol;
      final int ltpPaise = quote?.ltpPaise ??
          metadata?.initialPricePaise ??
          holding.avgCostPaise;

      valuations.add(
        HoldingValuation.fromHoldingAndPrice(
          holding: holding,
          companyName: companyName,
          ltpPaise: ltpPaise,
        ),
      );
    }

    final Map<String, HoldingValuation> valuationsBySymbol =
        Map<String, HoldingValuation>.unmodifiable(<String, HoldingValuation>{
      for (final HoldingValuation valuation in valuations)
        valuation.symbol: valuation,
    });

    final PortfolioSummary summary = PortfolioSummary.fromValuations(valuations);

    final List<HoldingValuation> sortedValuations =
        List<HoldingValuation>.of(valuations)
          ..sort(
            (HoldingValuation a, HoldingValuation b) => _compareValuations(
              a,
              b,
              effectiveField,
              effectiveDirection,
            ),
          );

    final List<String> sortedSymbols = List<String>.unmodifiable(
      sortedValuations.map((HoldingValuation v) => v.symbol),
    );

    emit(
      state.copyWith(
        status: status ?? state.status,
        valuationsBySymbol: valuationsBySymbol,
        sortedSymbols: sortedSymbols,
        summary: summary,
        sortField: effectiveField,
        sortDirection: effectiveDirection,
      ),
    );
  }

  static SortDirection _defaultDirectionFor(HoldingsSortField field) {
    switch (field) {
      case HoldingsSortField.pnl:
      case HoldingsSortField.currentValue:
        return SortDirection.descending;
      case HoldingsSortField.symbol:
        return SortDirection.ascending;
    }
  }

  static int _compareValuations(
    HoldingValuation a,
    HoldingValuation b,
    HoldingsSortField field,
    SortDirection direction,
  ) {
    final int primary;
    switch (field) {
      case HoldingsSortField.pnl:
        primary = a.pnlPaise.compareTo(b.pnlPaise);
      case HoldingsSortField.currentValue:
        primary = a.currentValuePaise.compareTo(b.currentValuePaise);
      case HoldingsSortField.symbol:
        primary = a.symbol.compareTo(b.symbol);
    }

    final int directed =
        direction == SortDirection.ascending ? primary : -primary;
    if (directed != 0) {
      return directed;
    }
    return a.symbol.compareTo(b.symbol);
  }

  @override
  Future<void> close() async {
    await _holdingsSubscription?.cancel();
    await _quotesSubscription?.cancel();
    _holdingsSubscription = null;
    _quotesSubscription = null;
    return super.close();
  }
}
