import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/di/service_locator.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/screens/market_screen.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/order_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/wallet_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/order_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/wallet_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_bloc.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_event.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/order_confirmation_screen.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/trade_ticket_screen.dart';
import 'package:trading_app/features/watchlist/data/datasources/watchlist_local_data_source.dart';
import 'package:trading_app/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/screens/watchlist_screen.dart';

void main() {
  group('MainShellScreen tab disposal while MarketBloc streams', () {
    testWidgets(
        'switching across all tabs while MarketBloc streams at 100 ticks/sec throws zero errors and stays fresh',
        (WidgetTester tester) async {
      final GetIt sl = GetIt.asNewInstance();
      await configureDependencies(
        keyValueStore: InMemoryKeyValueStore(),
        getIt: sl,
      );
      addTearDown(() async {
        await sl.reset();
      });

      await tester.pumpWidget(
        TradingApp(
          getIt: sl,
          autoStartMarketFeed: true,
        ),
      );
      await tester.pump();
      await tester.pump();

      final MockMarketDataFeed feed = sl<MockMarketDataFeed>();
      feed.setTickRate(10); // 100 ticks/sec across 10 stocks

      for (final String tabKey in const <String>[
        'nav_tab_watchlist',
        'nav_tab_trade',
        'nav_tab_holdings',
        'nav_tab_market',
        'nav_tab_watchlist',
        'nav_tab_market',
      ]) {
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.tap(find.byKey(ValueKey<String>(tabKey)));
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(tester.takeException(), isNull);
      expect(find.byType(MarketScreen), findsOneWidget);

      final int latestRelianceLtp = feed.getQuote('RELIANCE')!.ltpPaise;
      feed.stop();
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('market_row_RELIANCE')),
          matching: find.text(DecimalMath.formatRupees(latestRelianceLtp)),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('WatchlistScreen drag-reorder & removal under active tick stream', () {
    testWidgets(
        'drag-reordering and removing a stock while feed streams ticks throws zero errors and keeps moved row live',
        (WidgetTester tester) async {
      final InMemoryKeyValueStore kvStore = InMemoryKeyValueStore();
      final MockMarketDataFeed feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 10,
        random: math.Random(33),
      );
      final MarketRepositoryImpl marketRepository =
          MarketRepositoryImpl(feed: feed);
      final MarketBloc marketBloc = MarketBloc(repository: marketRepository);
      final WatchlistRepositoryImpl watchlistRepository =
          WatchlistRepositoryImpl(WatchlistLocalDataSource(kvStore));
      final WatchlistBloc watchlistBloc =
          WatchlistBloc(repository: watchlistRepository);

      addTearDown(() async {
        feed.stop();
        await watchlistBloc.close();
        await marketBloc.close();
        marketRepository.dispose();
      });

      marketBloc.add(const MarketStarted());
      watchlistBloc.add(const WatchlistLoadRequested());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<MarketBloc>.value(value: marketBloc),
              BlocProvider<WatchlistBloc>.value(value: watchlistBloc),
            ],
            child: const WatchlistScreen(),
          ),
        ),
      );
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      // Drag RELIANCE while live 100 ticks/sec stream is running.
      await tester.drag(
        find.byKey(const ValueKey<String>('watchlist_drag_primary_RELIANCE')),
        const Offset(0, 150),
      );
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
      expect(
        watchlistBloc.state.activeWatchlist!.symbols.first,
        isNot('RELIANCE'),
      );

      // Remove TCS while live ticks continue streaming.
      await tester.tap(
        find.byKey(const ValueKey<String>('watchlist_remove_primary_TCS')),
      );
      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('primary_TCS')),
        findsNothing,
      );

      // Stop timer and verify moved RELIANCE row matches latest feed LTP.
      feed.stop();
      await tester.pumpAndSettle();

      final int relianceLtp = feed.getQuote('RELIANCE')!.ltpPaise;
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('primary_RELIANCE')),
          matching: find.text(DecimalMath.formatRupees(relianceLtp)),
        ),
        findsOneWidget,
      );
    });
  });

  group('TradeTicketScreen controller sync & OrderConfirmationScreen back nav',
      () {
    testWidgets(
        'TradeTicketPreFilled clears prior non-empty quantity text controller and OrderConfirmationScreen AppBar back returns cleanly',
        (WidgetTester tester) async {
      final GetIt sl = GetIt.asNewInstance();
      await configureDependencies(
        keyValueStore: InMemoryKeyValueStore(),
        getIt: sl,
      );
      addTearDown(() async {
        await sl.reset();
      });

      await tester.pumpWidget(
        TradingApp(
          getIt: sl,
          autoStartMarketFeed: false,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Go to Trade tab and type "5".
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_trade')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '5',
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('trade_quantity_field')),
            )
            .controller!
            .text,
        '5',
      );

      // 2. Switch to Market tab and tap INFY -> pushed TradeTicketScreen must clear controller to ''.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_market')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('market_row_INFY')));
      await tester.pumpAndSettle();

      expect(find.byType(TradeTicketScreen), findsOneWidget);
      final TextField pushedQtyField = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
      );
      expect(pushedQtyField.controller!.text, isEmpty);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey<String>('trade_submit_button')),
            )
            .onPressed,
        isNull,
      );

      // 3. Submit order on pushed TradeTicketScreen and pop OrderConfirmationScreen via AppBar BackButton.
      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '2',
      );
      await tester.pump();
      final Finder submitButton =
          find.byKey(const ValueKey<String>('trade_submit_button'));
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.byType(OrderConfirmationScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // pushReplacement replaced pushed TradeTicketScreen, so Back returns directly to MarketScreen.
      expect(find.byType(OrderConfirmationScreen), findsNothing);
      expect(find.byType(TradeTicketScreen), findsNothing);
      expect(find.byType(MarketScreen), findsOneWidget);

      // 4. Verify Trade tab also shows cleared quantity controller & recent order.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_trade')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('trade_quantity_field')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        find.byKey(const ValueKey<String>('trade_recent_orders_list')),
        findsOneWidget,
      );
    });

    testWidgets(
        'TradeTicketPreFilled on mounted TradeTicketScreen and AppBar BackButton from tab TradeTicketScreen sync controller cleanly',
        (WidgetTester tester) async {
      final PortfolioPersistenceStore store =
          PortfolioPersistenceStore(InMemoryKeyValueStore());
      final MockMarketDataFeed feed = MockMarketDataFeed();
      final MarketRepositoryImpl marketRepository =
          MarketRepositoryImpl(feed: feed);
      final WalletRepositoryImpl walletRepository = WalletRepositoryImpl(
        localDataSource: WalletLocalDataSource(store),
      );
      final HoldingsRepositoryImpl holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store),
      );
      final OrderRepositoryImpl orderRepository = OrderRepositoryImpl(
        localDataSource: OrderLocalDataSource(store),
      );
      final ExecuteTradeOrderUseCase executeUseCase = ExecuteTradeOrderUseCase(
        portfolioStore: store,
        marketRepository: marketRepository,
      );
      final TradeTicketBloc bloc = TradeTicketBloc(
        executeTradeOrder: executeUseCase,
        walletRepository: walletRepository,
        holdingsRepository: holdingsRepository,
        orderRepository: orderRepository,
        marketRepository: marketRepository,
      );

      addTearDown(() async {
        await bloc.close();
        marketRepository.dispose();
        store.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<TradeTicketBloc>.value(
            value: bloc,
            child: const TradeTicketScreen(isPushedRoute: false),
          ),
        ),
      );

      bloc.add(const TradeTicketStarted());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '7',
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('trade_quantity_field')),
            )
            .controller!
            .text,
        '7',
      );

      // Dispatch TradeTicketPreFilled while TradeTicketScreen is mounted.
      bloc.add(
        const TradeTicketPreFilled(symbol: 'TCS', side: OrderSide.buy),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('trade_quantity_field')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButton<String>>(
              find.byKey(const ValueKey<String>('trade_symbol_selector')),
            )
            .value,
        'TCS',
      );

      // Submit from tab TradeTicketScreen and pop OrderConfirmationScreen via AppBar BackButton.
      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '1',
      );
      await tester.pump();
      final Finder submitFinder =
          find.byKey(const ValueKey<String>('trade_submit_button'));
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(find.byType(OrderConfirmationScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(TradeTicketScreen), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('trade_quantity_field')),
            )
            .controller!
            .text,
        isEmpty,
      );
    });
  });
}
