import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/screens/market_screen.dart';
import 'package:trading_app/features/market/presentation/widgets/market_stock_row.dart';

void main() {
  group('MarketStockRow cell-level rebuild isolation', () {
    testWidgets(
      'ticking INFY rebuilds INFY dynamic cell ONLY; static cell and RELIANCE dynamic cell have 0 extra rebuilds',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed();
        final MarketRepositoryImpl repository =
            MarketRepositoryImpl(feed: feed);
        final MarketBloc bloc = MarketBloc(repository: repository);
        addTearDown(() async {
          await bloc.close();
          repository.dispose();
        });

        int infyStaticBuilds = 0;
        int infyDynamicBuilds = 0;
        int relianceStaticBuilds = 0;
        int relianceDynamicBuilds = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: BlocProvider<MarketBloc>.value(
              value: bloc,
              child: Scaffold(
                body: Column(
                  children: <Widget>[
                    MarketStockRow(
                      key: const ValueKey<String>('market_row_RELIANCE'),
                      symbol: 'RELIANCE',
                      onStaticCellBuild: () => relianceStaticBuilds++,
                      onDynamicCellBuild: () => relianceDynamicBuilds++,
                    ),
                    MarketStockRow(
                      key: const ValueKey<String>('market_row_INFY'),
                      symbol: 'INFY',
                      onStaticCellBuild: () => infyStaticBuilds++,
                      onDynamicCellBuild: () => infyDynamicBuilds++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        bloc.add(const MarketStarted());
        await tester.pump();
        await tester.pump();
        feed.stop();

        expect(infyStaticBuilds, 1);
        expect(infyDynamicBuilds, 1);
        expect(relianceStaticBuilds, 1);
        expect(relianceDynamicBuilds, 1);

        final int initialInfyLtp = feed.getQuote('INFY')!.ltpPaise;
        feed.emitTickForTest('INFY', initialInfyLtp + 300);
        await tester.pump();
        await tester.pump();

        expect(infyDynamicBuilds, 2);
        expect(infyStaticBuilds, 1);
        expect(relianceStaticBuilds, 1);
        expect(relianceDynamicBuilds, 1);

        // Second INFY tick still keeps other cells isolated.
        feed.emitTickForTest('INFY', initialInfyLtp + 600);
        await tester.pump();
        await tester.pump();

        expect(infyDynamicBuilds, 3);
        expect(infyStaticBuilds, 1);
        expect(relianceStaticBuilds, 1);
        expect(relianceDynamicBuilds, 1);

        // Settle flash animation and stop stream before teardown.
        bloc.add(const MarketStopped());
        await tester.pump();
        await tester.pumpAndSettle();
      },
    );
  });

  group('PriceFlashCell flash animations via MarketScreen', () {
    Color? flashBoxColor(WidgetTester tester, String symbol) {
      final DecoratedBox box = tester.widget<DecoratedBox>(
        find.byKey(ValueKey<String>('price_flash_box_$symbol')),
      );
      return (box.decoration as BoxDecoration).color;
    }

    testWidgets(
      'shows green flash on up tick, red flash on down tick, re-triggers same-direction flash, and skips unchanged tick',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed();
        final MarketRepositoryImpl repository =
            MarketRepositoryImpl(feed: feed);
        final MarketBloc bloc = MarketBloc(repository: repository);
        addTearDown(() async {
          await bloc.close();
          repository.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: BlocProvider<MarketBloc>.value(
              value: bloc,
              child: const MarketScreen(),
            ),
          ),
        );

        bloc.add(const MarketStarted());
        await tester.pump();
        await tester.pump();
        feed.stop();

        final int baseInfy = feed.getQuote('INFY')!.ltpPaise;

        // 1. Up tick -> green flash -> settles to transparent
        feed.emitTickForTest('INFY', baseInfy + 500);
        await tester.pump();
        await tester.pump();
        expect(flashBoxColor(tester, 'INFY'), TradingColors.light.gainFlash);

        await tester.pumpAndSettle();
        expect(flashBoxColor(tester, 'INFY'), Colors.transparent);

        // 2. Down tick -> red flash -> settles to transparent
        feed.emitTickForTest('INFY', baseInfy - 200);
        await tester.pump();
        await tester.pump();
        expect(flashBoxColor(tester, 'INFY'), TradingColors.light.lossFlash);

        await tester.pumpAndSettle();
        expect(flashBoxColor(tester, 'INFY'), Colors.transparent);

        // 3. Consecutive same-direction ticks re-trigger flash from full opacity
        feed.emitTickForTest('INFY', baseInfy + 100);
        await tester.pump();
        await tester.pump();
        expect(flashBoxColor(tester, 'INFY'), TradingColors.light.gainFlash);

        await tester.pump(const Duration(milliseconds: 200));
        final Color midFadeColor = flashBoxColor(tester, 'INFY')!;
        expect(midFadeColor.a, lessThan(TradingColors.light.gainFlash.a));
        expect(midFadeColor.a, greaterThan(0));

        // Another up tick while still fading must restart flash at full gainFlash
        feed.emitTickForTest('INFY', baseInfy + 250);
        await tester.pump();
        await tester.pump();
        expect(flashBoxColor(tester, 'INFY'), TradingColors.light.gainFlash);

        await tester.pumpAndSettle();
        expect(flashBoxColor(tester, 'INFY'), Colors.transparent);

        // 4. Unchanged tick (same price) does NOT flash
        feed.emitTickForTest('INFY', baseInfy + 250);
        await tester.pump();
        await tester.pump();
        expect(flashBoxColor(tester, 'INFY'), Colors.transparent);

        bloc.add(const MarketStopped());
        await tester.pump();
        await tester.pump();
      },
    );
  });

  group('MarketScreen controls, stress burst, and interaction', () {
    testWidgets(
      'tick-rate selector updates MarketBloc and survives 50+ ticks/sec burst smoothly',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed(
          ticksPerSecondPerStock: 5,
          random: math.Random(11),
        );
        final MarketRepositoryImpl repository =
            MarketRepositoryImpl(feed: feed);
        final MarketBloc bloc = MarketBloc(repository: repository);
        addTearDown(() async {
          await bloc.close();
          repository.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: BlocProvider<MarketBloc>.value(
              value: bloc,
              child: const MarketScreen(),
            ),
          ),
        );

        expect(find.text('PAUSED'), findsOneWidget);
        expect(find.text('50 ticks/sec total'), findsOneWidget);

        bloc.add(const MarketStarted());
        await tester.pump();
        await tester.pump();
        expect(find.text('LIVE'), findsOneWidget);

        // Switch tick rate to 10/s (100 ticks/sec total)
        await tester.tap(find.byKey(const ValueKey<String>('tick_rate_10')));
        await tester.pump();
        await tester.pump();
        expect(bloc.state.ticksPerSecondPerStock, 10);
        expect(find.text('100 ticks/sec total'), findsOneWidget);

        // Switch tick rate to 20/s (200 ticks/sec total)
        await tester.tap(find.byKey(const ValueKey<String>('tick_rate_20')));
        await tester.pump();
        await tester.pump();
        expect(bloc.state.ticksPerSecondPerStock, 20);
        expect(find.text('200 ticks/sec total'), findsOneWidget);

        // Pump 1 second of live 200 ticks/sec burst (50 frames x 20ms)
        for (int i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(tester.takeException(), isNull);
        for (final StockMetadata stock in kMarketStocks) {
          expect(
            bloc.state.quoteFor(stock.symbol)!.tickSequence,
            greaterThan(0),
          );
        }

        bloc.add(const MarketStopped());
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.text('PAUSED'), findsOneWidget);
      },
    );

    testWidgets('row tap invokes onStockTap with tapped symbol',
        (WidgetTester tester) async {
      final MockMarketDataFeed feed = MockMarketDataFeed();
      final MarketRepositoryImpl repository = MarketRepositoryImpl(feed: feed);
      final MarketBloc bloc = MarketBloc(repository: repository);
      addTearDown(() async {
        await bloc.close();
        repository.dispose();
      });

      String? tappedSymbol;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<MarketBloc>.value(
            value: bloc,
            child: MarketScreen(
              onStockTap: (String symbol) => tappedSymbol = symbol,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey<String>('market_row_INFY')));
      await tester.pump();

      expect(tappedSymbol, 'INFY');
    });
  });
}
