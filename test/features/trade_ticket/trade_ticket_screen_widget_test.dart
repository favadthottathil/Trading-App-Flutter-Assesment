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
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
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

void main() {
  group('TradeTicketScreen widget tests', () {
    late PortfolioPersistenceStore store;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;
    late WalletRepositoryImpl walletRepository;
    late HoldingsRepositoryImpl holdingsRepository;
    late OrderRepositoryImpl orderRepository;
    late ExecuteTradeOrderUseCase executeUseCase;

    setUp(() {
      store = PortfolioPersistenceStore(InMemoryKeyValueStore());
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(21),
      );
      marketRepository = MarketRepositoryImpl(feed: feed);
      walletRepository = WalletRepositoryImpl(
        localDataSource: WalletLocalDataSource(store),
      );
      holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store),
      );
      orderRepository = OrderRepositoryImpl(
        localDataSource: OrderLocalDataSource(store),
      );
      executeUseCase = ExecuteTradeOrderUseCase(
        portfolioStore: store,
        marketRepository: marketRepository,
      );
    });

    tearDown(() {
      marketRepository.dispose();
      store.dispose();
    });

    TradeTicketBloc createBloc() => TradeTicketBloc(
          executeTradeOrder: executeUseCase,
          walletRepository: walletRepository,
          holdingsRepository: holdingsRepository,
          orderRepository: orderRepository,
          marketRepository: marketRepository,
        );

    testWidgets('10-stock selector switches stocks and updates live LTP & order value',
        (WidgetTester tester) async {
      final TradeTicketBloc bloc = createBloc();
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<TradeTicketBloc>.value(
            value: bloc,
            child: const TradeTicketScreen(),
          ),
        ),
      );

      bloc.add(const TradeTicketStarted());
      await tester.pumpAndSettle();

      // Open the dropdown and verify all 10 stocks are selectable.
      await tester.tap(
        find.byKey(const ValueKey<String>('trade_symbol_selector')),
      );
      await tester.pumpAndSettle();

      for (final StockMetadata stock in kMarketStocks) {
        expect(
          find.text('${stock.symbol} · ${stock.companyName}'),
          findsWidgets,
        );
      }

      // Select INFY.
      final Finder infyMenuItem = find.text('INFY · Infosys Ltd.').last;
      await tester.ensureVisible(infyMenuItem);
      await tester.tap(infyMenuItem);
      await tester.pumpAndSettle();

      expect(bloc.state.selectedSymbol, 'INFY');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('trade_live_ltp')))
            .data,
        DecimalMath.formatRupees(
          kMarketStockBySymbol['INFY']!.initialPricePaise,
        ),
      );

      // Enter quantity 2 and verify live tick updates LTP and projected order value.
      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '2',
      );
      await tester.pump();

      feed.emitTickForTest('INFY', 200000);
      await tester.pump();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('trade_live_ltp')))
            .data,
        '₹2,000.00',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('trade_order_value')),
            )
            .data,
        '₹4,000.00',
      );
    });

    testWidgets(
        'displays inline validation errors for fractional, zero, negative, insufficient balance, and insufficient held qty',
        (WidgetTester tester) async {
      await store.runTransaction<void>((PortfolioSnapshot cur) {
        return (
          next: cur.copyWith(walletBalancePaise: 500000), // ₹5,000.00
          result: null,
        );
      });
      await holdingsRepository.upsertHolding(
        const Holding(symbol: 'RELIANCE', quantity: 2, totalCostPaise: 500000),
      );
      feed.emitTickForTest('RELIANCE', 300000); // ₹3,000.00

      final TradeTicketBloc bloc = createBloc();
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<TradeTicketBloc>.value(
            value: bloc,
            child: const TradeTicketScreen(),
          ),
        ),
      );

      bloc.add(const TradeTicketStarted());
      await tester.pumpAndSettle();

      final Finder qtyField =
          find.byKey(const ValueKey<String>('trade_quantity_field'));
      final Finder submitButton =
          find.byKey(const ValueKey<String>('trade_submit_button'));

      await tester.enterText(qtyField, '1.5');
      await tester.pump();
      expect(
        find.text('Enter a whole number quantity (no decimals)'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

      await tester.enterText(qtyField, '0');
      await tester.pump();
      expect(find.text('Quantity must be greater than zero'), findsOneWidget);
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

      await tester.enterText(qtyField, '-2');
      await tester.pump();
      expect(find.text('Quantity must be greater than zero'), findsOneWidget);
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

      // Buy 2 * 3,000 = 6,000 > 5,000 wallet balance.
      await tester.enterText(qtyField, '2');
      await tester.pump();
      expect(find.text('Insufficient wallet balance'), findsOneWidget);
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

      // Switch to Sell: 2 <= 2 held -> valid!
      await tester.tap(find.text('Sell'));
      await tester.pump();
      expect(find.text('Insufficient wallet balance'), findsNothing);
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNotNull);

      // Sell 3 > 2 held -> insufficient held quantity!
      await tester.enterText(qtyField, '3');
      await tester.pump();
      expect(
        find.text('Insufficient held quantity (held: 2)'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);
    });

    testWidgets(
        'submits order, navigates to OrderConfirmationScreen, pops back to reset ticket and Recent Orders',
        (WidgetTester tester) async {
      feed.emitTickForTest('ITC', 50000); // ₹500.00

      final TradeTicketBloc bloc = createBloc();
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<TradeTicketBloc>.value(
            value: bloc,
            child: const TradeTicketScreen(),
          ),
        ),
      );

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketPreFilled(symbol: 'ITC', side: OrderSide.buy));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('trade_quantity_field')),
        '4',
      );
      await tester.pump();

      final Finder submitFinder =
          find.byKey(const ValueKey<String>('trade_submit_button'));
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      // Navigated to OrderConfirmationScreen.
      expect(find.byType(OrderConfirmationScreen), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('confirmation_symbol')),
            )
            .data,
        'ITC',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('confirmation_total_value')),
            )
            .data,
        '₹2,000.00',
      );

      // Tap Done to pop back to TradeTicketScreen.
      await tester.tap(
        find.byKey(const ValueKey<String>('order_confirmation_done_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TradeTicketScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('trade_recent_orders_list')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('trade_held_quantity')),
            )
            .data,
        '4 Qty',
      );
    });

    testWidgets('isPushedRoute displays AppBar back button',
        (WidgetTester tester) async {
      final TradeTicketBloc bloc = createBloc();
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<TradeTicketBloc>.value(
            value: bloc,
            child: const TradeTicketScreen(isPushedRoute: true),
          ),
        ),
      );

      bloc.add(const TradeTicketStarted());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('trade_back_button')),
        findsOneWidget,
      );
    });
  });
}
