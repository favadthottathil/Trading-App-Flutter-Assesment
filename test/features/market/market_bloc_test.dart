import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';

class _MockMarketRepository extends Mock implements MarketRepository {}

Map<String, StockQuote> _buildInitialQuotes(DateTime timestamp) {
  return Map<String, StockQuote>.unmodifiable(<String, StockQuote>{
    for (final StockMetadata stock in kMarketStocks)
      stock.symbol: StockQuote(
        symbol: stock.symbol,
        companyName: stock.companyName,
        ltpPaise: stock.initialPricePaise,
        previousClosePaise: stock.initialPricePaise,
        lastTickDirection: PriceDirection.unchanged,
        tickSequence: 0,
        updatedAt: timestamp,
      ),
  });
}

void main() {
  late _MockMarketRepository repository;
  late StreamController<MarketTick> tickController;
  late Map<String, StockQuote> initialQuotes;
  final DateTime initialTime = DateTime(2026, 1, 1, 9, 15);

  setUp(() {
    repository = _MockMarketRepository();
    tickController = StreamController<MarketTick>.broadcast();
    initialQuotes = _buildInitialQuotes(initialTime);

    when(() => repository.currentQuotes).thenReturn(initialQuotes);
    when(() => repository.ticksPerSecondPerStock).thenReturn(5);
    when(() => repository.tickStream).thenAnswer((_) => tickController.stream);
    when(() => repository.start()).thenReturn(null);
    when(() => repository.stop()).thenReturn(null);
    when(() => repository.setTickRate(any())).thenReturn(null);
  });

  tearDown(() async {
    await tickController.close();
  });

  group('MarketBloc', () {
    test('initializes synchronously with 10 stock quotes and not streaming',
        () {
      final MarketBloc bloc = MarketBloc(repository: repository);
      addTearDown(bloc.close);

      expect(bloc.state.quotes.length, 10);
      expect(bloc.state.ticksPerSecondPerStock, 5);
      expect(bloc.state.isStreaming, isFalse);
      expect(
        bloc.state.quoteFor('INFY')?.ltpPaise,
        kMarketStockBySymbol['INFY']!.initialPricePaise,
      );
    });

    blocTest<MarketBloc, MarketState>(
      'MarketStarted starts repository and tick updates affect only target symbol',
      build: () => MarketBloc(repository: repository),
      act: (MarketBloc bloc) async {
        bloc.add(const MarketStarted());
        await Future<void>.delayed(Duration.zero);
        tickController.add(
          MarketTick(
            symbol: 'INFY',
            ltpPaise: 185000,
            previousClosePaise: 184230,
            direction: PriceDirection.up,
            timestamp: DateTime(2026, 1, 1, 9, 15, 1),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        tickController.add(
          MarketTick(
            symbol: 'INFY',
            ltpPaise: 185000,
            previousClosePaise: 184230,
            direction: PriceDirection.unchanged,
            timestamp: DateTime(2026, 1, 1, 9, 15, 2),
          ),
        );
        await Future<void>.delayed(Duration.zero);
      },
      verify: (MarketBloc bloc) {
        verify(() => repository.start()).called(1);
        expect(bloc.state.isStreaming, isTrue);

        final StockQuote infy = bloc.state.quoteFor('INFY')!;
        expect(infy.ltpPaise, 185000);
        expect(infy.lastTickDirection, PriceDirection.unchanged);
        // Incremented once for up tick, NOT incremented for unchanged tick.
        expect(infy.tickSequence, 1);

        final StockQuote reliance = bloc.state.quoteFor('RELIANCE')!;
        expect(reliance, initialQuotes['RELIANCE']);
        expect(reliance.tickSequence, 0);
      },
    );

    blocTest<MarketBloc, MarketState>(
      'MarketTickRateChanged updates state and delegates to repository',
      build: () => MarketBloc(repository: repository),
      act: (MarketBloc bloc) {
        bloc.add(const MarketTickRateChanged(10));
        bloc.add(const MarketTickRateChanged(99));
      },
      expect: () => <MarketState>[
        MarketState(
          quotes: initialQuotes,
          ticksPerSecondPerStock: 10,
          isStreaming: false,
        ),
        MarketState(
          quotes: initialQuotes,
          ticksPerSecondPerStock: 50,
          isStreaming: false,
        ),
      ],
      verify: (_) {
        verify(() => repository.setTickRate(10)).called(1);
        verify(() => repository.setTickRate(50)).called(1);
      },
    );

    blocTest<MarketBloc, MarketState>(
      'MarketStopped stops repository and ignores subsequent stream ticks',
      build: () => MarketBloc(repository: repository),
      act: (MarketBloc bloc) async {
        bloc.add(const MarketStarted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const MarketStopped());
        await Future<void>.delayed(Duration.zero);
        tickController.add(
          MarketTick(
            symbol: 'RELIANCE',
            ltpPaise: 300000,
            previousClosePaise: 294550,
            direction: PriceDirection.up,
            timestamp: DateTime(2026, 1, 1, 9, 16),
          ),
        );
        await Future<void>.delayed(Duration.zero);
      },
      verify: (MarketBloc bloc) {
        verify(() => repository.stop()).called(1);
        expect(bloc.state.isStreaming, isFalse);
        expect(bloc.state.quoteFor('RELIANCE'), initialQuotes['RELIANCE']);
      },
    );

    test('close cancels subscription without disposing shared repository',
        () async {
      final MarketBloc bloc = MarketBloc(repository: repository);
      bloc.add(const MarketStarted());
      await Future<void>.delayed(Duration.zero);

      await bloc.close();

      verifyNever(() => repository.dispose());
    });
  });
}
