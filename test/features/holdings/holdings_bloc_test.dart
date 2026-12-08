import 'dart:async';
import 'dart:math' as math;

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';

class _MockHoldingsRepository extends Mock implements HoldingsRepository {}

class _MockMarketRepository extends Mock implements MarketRepository {}

void _expectSummaryEqualsRowSums(HoldingsState state) {
  int sumInvested = 0;
  int sumCurrent = 0;
  int sumPnl = 0;
  for (final HoldingValuation valuation in state.valuationsBySymbol.values) {
    sumInvested += valuation.investedPaise;
    sumCurrent += valuation.currentValuePaise;
    sumPnl += valuation.pnlPaise;
  }

  expect(state.summary.totalInvestedPaise, sumInvested);
  expect(state.summary.totalCurrentValuePaise, sumCurrent);
  expect(state.summary.totalPnlPaise, sumPnl);
}

void main() {
  group('HoldingsBloc with live MarketRepositoryImpl & HoldingsRepositoryImpl',
      () {
    late PortfolioPersistenceStore store;
    late HoldingsRepositoryImpl holdingsRepository;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;

    setUp(() {
      store = PortfolioPersistenceStore(InMemoryKeyValueStore());
      holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store),
      );
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(17),
      );
      marketRepository = MarketRepositoryImpl(feed: feed);
    });

    tearDown(() {
      marketRepository.dispose();
      store.dispose();
    });

    test(
        'computes exact summary == sum(rows) and dynamically re-sorts when ticks cross P&L',
        () async {
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'INFY',
          quantity: 10,
          totalCostPaise: 10 * kMarketStockBySymbol['INFY']!.initialPricePaise,
        ),
      );
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'RELIANCE',
          quantity: 10,
          totalCostPaise:
              10 * kMarketStockBySymbol['RELIANCE']!.initialPricePaise,
        ),
      );

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      bloc.add(const HoldingsStarted());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, HoldingsStatus.loaded);
      // Both start at 0 P&L -> deterministic symbol ascending tie-breaker: INFY, RELIANCE.
      expect(bloc.state.sortedSymbols, <String>['INFY', 'RELIANCE']);
      _expectSummaryEqualsRowSums(bloc.state);

      // Tick RELIANCE up -> RELIANCE P&L > INFY P&L -> RELIANCE moves to index 0.
      final int relianceBase =
          kMarketStockBySymbol['RELIANCE']!.initialPricePaise;
      feed.emitTickForTest('RELIANCE', relianceBase + 500);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.sortedSymbols, <String>['RELIANCE', 'INFY']);
      expect(bloc.state.valuationFor('RELIANCE')!.pnlPaise, 5000);
      _expectSummaryEqualsRowSums(bloc.state);

      // Tick INFY higher so INFY P&L (10000) > RELIANCE P&L (5000) -> INFY returns to index 0.
      final int infyBase = kMarketStockBySymbol['INFY']!.initialPricePaise;
      feed.emitTickForTest('INFY', infyBase + 1000);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.sortedSymbols, <String>['INFY', 'RELIANCE']);
      expect(bloc.state.valuationFor('INFY')!.pnlPaise, 10000);
      _expectSummaryEqualsRowSums(bloc.state);
    });

    test(
        'enforces deterministic symbol ascending tie-breaker across all sort modes',
        () async {
      // Insert in reverse alphabetical order with identical cost & zero P&L.
      for (final String symbol in <String>['TCS', 'INFY', 'AXISBANK']) {
        final int price = kMarketStockBySymbol[symbol]!.initialPricePaise;
        await holdingsRepository.upsertHolding(
          Holding(symbol: symbol, quantity: 1, totalCostPaise: price),
        );
      }

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      bloc.add(const HoldingsStarted());
      await Future<void>.delayed(Duration.zero);

      // P&L descending with all 0 P&L -> AXISBANK, INFY, TCS.
      expect(bloc.state.sortField, HoldingsSortField.pnl);
      expect(bloc.state.sortDirection, SortDirection.descending);
      expect(bloc.state.sortedSymbols, <String>['AXISBANK', 'INFY', 'TCS']);

      // Toggle P&L to ascending -> tie-breaker still symbol ascending!
      bloc.add(const HoldingsSortChanged(HoldingsSortField.pnl));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortDirection, SortDirection.ascending);
      expect(bloc.state.sortedSymbols, <String>['AXISBANK', 'INFY', 'TCS']);

      // Switch to symbol -> defaults to ascending; tap again -> descending.
      bloc.add(const HoldingsSortChanged(HoldingsSortField.symbol));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortField, HoldingsSortField.symbol);
      expect(bloc.state.sortDirection, SortDirection.ascending);
      expect(bloc.state.sortedSymbols, <String>['AXISBANK', 'INFY', 'TCS']);

      bloc.add(const HoldingsSortChanged(HoldingsSortField.symbol));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortDirection, SortDirection.descending);
      expect(bloc.state.sortedSymbols, <String>['TCS', 'INFY', 'AXISBANK']);

      // Switch to currentValue -> defaults to descending.
      bloc.add(const HoldingsSortChanged(HoldingsSortField.currentValue));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortField, HoldingsSortField.currentValue);
      expect(bloc.state.sortDirection, SortDirection.descending);
      // TCS (412875) > INFY (184230) > AXISBANK (115870)
      expect(bloc.state.sortedSymbols, <String>['TCS', 'INFY', 'AXISBANK']);

      // Explicit direction override works directly.
      bloc.add(
        const HoldingsSortChanged(
          HoldingsSortField.currentValue,
          direction: SortDirection.ascending,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortDirection, SortDirection.ascending);
      expect(bloc.state.sortedSymbols, <String>['AXISBANK', 'INFY', 'TCS']);
    });

    test(
        'reacts to live watchHoldings() changes and preserves summary invariant',
        () async {
      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      bloc.add(const HoldingsStarted());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortedSymbols, isEmpty);
      _expectSummaryEqualsRowSums(bloc.state);

      await holdingsRepository.upsertHolding(
        const Holding(symbol: 'SBIN', quantity: 4, totalCostPaise: 320000),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortedSymbols, <String>['SBIN']);
      _expectSummaryEqualsRowSums(bloc.state);

      await holdingsRepository.removeHolding('SBIN');
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.sortedSymbols, isEmpty);
      _expectSummaryEqualsRowSums(bloc.state);
    });

    test(
        '10-stock 50+ ticks/sec stress test maintains exact invariants on every emission',
        () async {
      for (int i = 0; i < kMarketStocks.length; i++) {
        final StockMetadata stock = kMarketStocks[i];
        final int qty = i + 1;
        await holdingsRepository.upsertHolding(
          Holding(
            symbol: stock.symbol,
            quantity: qty,
            totalCostPaise: qty * (stock.initialPricePaise - 250),
          ),
        );
      }

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      final List<HoldingsState> observedStates = <HoldingsState>[];
      final StreamSubscription<HoldingsState> stateSub =
          bloc.stream.listen(observedStates.add);
      addTearDown(stateSub.cancel);

      bloc.add(const HoldingsStarted());
      await Future<void>.delayed(Duration.zero);

      // 10 ticks/sec/stock across 10 stocks = 100 ticks/sec (>50 ticks/sec).
      marketRepository.setTickRate(10);
      marketRepository.start();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      marketRepository.stop();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(observedStates.length, greaterThan(25));
      for (final HoldingsState state in observedStates) {
        expect(state.sortedSymbols, hasLength(kMarketStocks.length));
        _expectSummaryEqualsRowSums(state);
        for (int i = 0; i < state.sortedSymbols.length - 1; i++) {
          final HoldingValuation a =
              state.valuationFor(state.sortedSymbols[i])!;
          final HoldingValuation b =
              state.valuationFor(state.sortedSymbols[i + 1])!;
          expect(a.pnlPaise, greaterThanOrEqualTo(b.pnlPaise));
          if (a.pnlPaise == b.pnlPaise) {
            expect(a.symbol.compareTo(b.symbol), lessThan(0));
          }
        }
      }
    });
  });

  group('HoldingsBloc subscription lifecycle', () {
    late _MockHoldingsRepository holdingsRepository;
    late _MockMarketRepository marketRepository;
    late StreamController<List<Holding>> holdingsController;
    late StreamController<Map<String, StockQuote>> quotesController;

    setUp(() {
      holdingsRepository = _MockHoldingsRepository();
      marketRepository = _MockMarketRepository();
      holdingsController = StreamController<List<Holding>>.broadcast();
      quotesController = StreamController<Map<String, StockQuote>>.broadcast();

      when(() => holdingsRepository.loadHoldings())
          .thenAnswer((_) async => const <Holding>[]);
      when(() => holdingsRepository.watchHoldings())
          .thenAnswer((_) => holdingsController.stream);
      when(() => marketRepository.currentQuotes)
          .thenReturn(const <String, StockQuote>{});
      when(() => marketRepository.quotesStream)
          .thenAnswer((_) => quotesController.stream);
    });

    tearDown(() async {
      await holdingsController.close();
      await quotesController.close();
    });

    blocTest<HoldingsBloc, HoldingsState>(
      'close cancels both subscriptions without disposing shared repositories',
      build: () => HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      ),
      act: (HoldingsBloc bloc) async {
        bloc.add(const HoldingsStarted());
        await Future<void>.delayed(Duration.zero);
        await bloc.close();
      },
      verify: (_) {
        expect(holdingsController.hasListener, isFalse);
        expect(quotesController.hasListener, isFalse);
        verifyNever(() => marketRepository.dispose());
      },
    );
  });
}
