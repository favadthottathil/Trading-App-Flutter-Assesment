import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:trading_app/features/holdings/presentation/screens/holdings_screen.dart';
import 'package:trading_app/features/holdings/presentation/widgets/holding_row.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';

int _parseRupeesTextToPaise(String text) {
  final String trimmed = text.trim();
  final bool isNegative = trimmed.startsWith('-');
  final String cleaned = trimmed
      .replaceAll('+', '')
      .replaceAll('-', '')
      .replaceAll('₹', '')
      .replaceAll(',', '');
  final List<String> parts = cleaned.split('.');
  final int rupees = int.parse(parts[0]);
  final int paise = int.parse(parts[1]);
  final int absPaise = (rupees * 100) + paise;
  return isNegative ? -absPaise : absPaise;
}

void main() {
  group('HoldingsScreen widget tests', () {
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
        random: math.Random(7),
      );
      marketRepository = MarketRepositoryImpl(feed: feed);
    });

    tearDown(() {
      marketRepository.dispose();
      store.dispose();
    });

    testWidgets('renders empty state when portfolio has no holdings',
        (WidgetTester tester) async {
      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: const HoldingsScreen(),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('holdings_empty_state')),
        findsOneWidget,
      );
      expect(find.text('No holdings yet'), findsOneWidget);

      final Text investedText = tester.widget<Text>(
        find.byKey(const ValueKey<String>('summary_invested_value')),
      );
      final Text pnlText = tester.widget<Text>(
        find.byKey(const ValueKey<String>('summary_pnl_value')),
      );
      expect(investedText.data, '₹0.00');
      expect(pnlText.data, '₹0.00');
    });

    testWidgets(
        'updates summary and rows live while preserving exact rendered row-sum consistency',
        (WidgetTester tester) async {
      final int relianceCost =
          2 * (kMarketStockBySymbol['RELIANCE']!.initialPricePaise - 1000);
      final int infyCost =
          5 * (kMarketStockBySymbol['INFY']!.initialPricePaise + 500);

      await holdingsRepository.upsertHolding(
        Holding(symbol: 'RELIANCE', quantity: 2, totalCostPaise: relianceCost),
      );
      await holdingsRepository.upsertHolding(
        Holding(symbol: 'INFY', quantity: 5, totalCostPaise: infyCost),
      );

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: const HoldingsScreen(),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      void verifyRenderedRowSumConsistency() {
        final String summaryCurrentStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('summary_current_value')),
            )
            .data!;
        final String summaryPnlStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('summary_pnl_value')),
            )
            .data!;

        final String relianceCurrentStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('holding_current_RELIANCE')),
            )
            .data!;
        final String infyCurrentStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('holding_current_INFY')),
            )
            .data!;

        final String reliancePnlStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('holding_pnl_RELIANCE')),
            )
            .data!;
        final String infyPnlStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('holding_pnl_INFY')),
            )
            .data!;

        expect(
          _parseRupeesTextToPaise(summaryCurrentStr),
          _parseRupeesTextToPaise(relianceCurrentStr) +
              _parseRupeesTextToPaise(infyCurrentStr),
        );
        expect(
          _parseRupeesTextToPaise(summaryPnlStr),
          _parseRupeesTextToPaise(reliancePnlStr) +
              _parseRupeesTextToPaise(infyPnlStr),
        );
      }

      verifyRenderedRowSumConsistency();

      // Emit live price ticks for both held stocks and re-verify rendered sums.
      feed.emitTickForTest(
        'INFY',
        kMarketStockBySymbol['INFY']!.initialPricePaise + 1200,
      );
      await tester.pump();
      await tester.pump();
      verifyRenderedRowSumConsistency();

      feed.emitTickForTest(
        'RELIANCE',
        kMarketStockBySymbol['RELIANCE']!.initialPricePaise - 2500,
      );
      await tester.pump();
      await tester.pump();
      verifyRenderedRowSumConsistency();
    });

    testWidgets('sort selector UI updates row order and toggles direction',
        (WidgetTester tester) async {
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'TCS',
          quantity: 3,
          totalCostPaise:
              3 * (kMarketStockBySymbol['TCS']!.initialPricePaise + 1000),
        ),
      );
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'INFY',
          quantity: 2,
          totalCostPaise:
              2 * (kMarketStockBySymbol['INFY']!.initialPricePaise - 500),
        ),
      );
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'AXISBANK',
          quantity: 1,
          totalCostPaise:
              kMarketStockBySymbol['AXISBANK']!.initialPricePaise - 2000,
        ),
      );

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: const HoldingsScreen(),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      double topY(String symbol) => tester
          .getTopLeft(find.byKey(ValueKey<String>('holding_row_$symbol')))
          .dy;

      // Default P&L descending: AXISBANK (+2000) > INFY (+1000) > TCS (-3000)
      expect(topY('AXISBANK'), lessThan(topY('INFY')));
      expect(topY('INFY'), lessThan(topY('TCS')));

      // Tap Symbol -> ascending: AXISBANK, INFY, TCS
      await tester.tap(find.byKey(const ValueKey<String>('holdings_sort_symbol')));
      await tester.pump();
      expect(topY('AXISBANK'), lessThan(topY('INFY')));
      expect(topY('INFY'), lessThan(topY('TCS')));

      // Tap Symbol again -> descending: TCS, INFY, AXISBANK
      await tester.tap(find.byKey(const ValueKey<String>('holdings_sort_symbol')));
      await tester.pump();
      expect(topY('TCS'), lessThan(topY('INFY')));
      expect(topY('INFY'), lessThan(topY('AXISBANK')));

      // Tap Value -> descending: TCS (~12.3k) > INFY (~3.6k) > AXISBANK (~1.1k)
      await tester.tap(
        find.byKey(const ValueKey<String>('holdings_sort_currentValue')),
      );
      await tester.pump();
      expect(topY('TCS'), lessThan(topY('INFY')));
      expect(topY('INFY'), lessThan(topY('AXISBANK')));
    });

    testWidgets('row tap invokes onHoldingTap with tapped symbol',
        (WidgetTester tester) async {
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'INFY',
          quantity: 2,
          totalCostPaise: 2 * kMarketStockBySymbol['INFY']!.initialPricePaise,
        ),
      );

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      String? tappedSymbol;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: HoldingsScreen(
              onHoldingTap: (String symbol) => tappedSymbol = symbol,
            ),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('holding_row_INFY')));
      await tester.pump();

      expect(tappedSymbol, 'INFY');
    });

    testWidgets(
        'ticking one stock rebuilds only that HoldingRow and not unaffected rows',
        (WidgetTester tester) async {
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'RELIANCE',
          quantity: 1,
          totalCostPaise: kMarketStockBySymbol['RELIANCE']!.initialPricePaise,
        ),
      );
      await holdingsRepository.upsertHolding(
        Holding(
          symbol: 'INFY',
          quantity: 1,
          totalCostPaise: kMarketStockBySymbol['INFY']!.initialPricePaise,
        ),
      );

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      int relianceBuilds = 0;
      int infyBuilds = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: Scaffold(
              body: Column(
                children: <Widget>[
                  BlocSelector<HoldingsBloc, HoldingsState, HoldingValuation?>(
                    selector: (HoldingsState s) =>
                        s.valuationsBySymbol['RELIANCE'],
                    builder: (BuildContext context, HoldingValuation? val) {
                      if (val == null) {
                        return const SizedBox.shrink();
                      }
                      return HoldingRow(
                        valuation: val,
                        onBuildDebug: () => relianceBuilds++,
                      );
                    },
                  ),
                  BlocSelector<HoldingsBloc, HoldingsState, HoldingValuation?>(
                    selector: (HoldingsState s) => s.valuationsBySymbol['INFY'],
                    builder: (BuildContext context, HoldingValuation? val) {
                      if (val == null) {
                        return const SizedBox.shrink();
                      }
                      return HoldingRow(
                        valuation: val,
                        onBuildDebug: () => infyBuilds++,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      expect(relianceBuilds, 1);
      expect(infyBuilds, 1);

      feed.emitTickForTest(
        'INFY',
        kMarketStockBySymbol['INFY']!.initialPricePaise + 400,
      );
      await tester.pump();
      await tester.pump();

      expect(infyBuilds, 2);
      expect(relianceBuilds, 1);
    });

    testWidgets(
        'all-10-stocks held stress rendering survives 100 ticks/sec burst smoothly',
        (WidgetTester tester) async {
      int expectedTotalInvested = 0;
      for (int i = 0; i < kMarketStocks.length; i++) {
        final StockMetadata stock = kMarketStocks[i];
        final int qty = i + 1;
        final int cost = qty * (stock.initialPricePaise - 100);
        expectedTotalInvested += cost;
        await holdingsRepository.upsertHolding(
          Holding(symbol: stock.symbol, quantity: qty, totalCostPaise: cost),
        );
      }

      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<HoldingsBloc>.value(
            value: bloc,
            child: const HoldingsScreen(),
          ),
        ),
      );

      bloc.add(const HoldingsStarted());
      await tester.pump();
      await tester.pump();

      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('summary_invested_value')),
            )
            .data,
        DecimalMath.formatRupees(expectedTotalInvested),
      );

      marketRepository.setTickRate(10);
      marketRepository.start();

      // Pump 1 second of 100 ticks/sec burst across all 10 held stocks.
      for (int i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      marketRepository.stop();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(bloc.state.sortedSymbols, hasLength(kMarketStocks.length));

      final String renderedSummaryCurrent = tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('summary_current_value')),
          )
          .data!;
      expect(
        _parseRupeesTextToPaise(renderedSummaryCurrent),
        bloc.state.summary.totalCurrentValuePaise,
      );
    });
  });
}
