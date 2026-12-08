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
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/order_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/wallet_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/order_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/wallet_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/order_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/wallet_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_bloc.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_event.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_state.dart';

class _MockWalletRepository extends Mock implements WalletRepository {}

class _MockHoldingsRepository extends Mock implements HoldingsRepository {}

class _MockOrderRepository extends Mock implements OrderRepository {}

class _MockMarketRepository extends Mock implements MarketRepository {}

void main() {
  group('TradeTicketBloc live integration', () {
    late InMemoryKeyValueStore kv;
    late PortfolioPersistenceStore store;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;
    late WalletRepositoryImpl walletRepository;
    late HoldingsRepositoryImpl holdingsRepository;
    late OrderRepositoryImpl orderRepository;
    late ExecuteTradeOrderUseCase executeUseCase;

    setUp(() {
      kv = InMemoryKeyValueStore();
      store = PortfolioPersistenceStore(kv);
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(11),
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

    TradeTicketBloc buildBloc() => TradeTicketBloc(
          executeTradeOrder: executeUseCase,
          walletRepository: walletRepository,
          holdingsRepository: holdingsRepository,
          orderRepository: orderRepository,
          marketRepository: marketRepository,
        );

    test(
        'computes projected value and re-validates live when market ticks cross wallet balance',
        () async {
      // Reduce wallet balance to ₹10,000.00 (1,000,000 paise).
      await store.runTransaction<void>((PortfolioSnapshot cur) {
        return (
          next: cur.copyWith(walletBalancePaise: 1000000),
          result: null,
        );
      });
      feed.emitTickForTest('INFY', 190000); // ₹1,900.00

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketPreFilled(symbol: 'INFY', side: OrderSide.buy));
      bloc.add(const TradeTicketQuantityChanged('5')); // 5 * 190,000 = 950,000
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.selectedSymbol, 'INFY');
      expect(bloc.state.liveLtpPaise, 190000);
      expect(bloc.state.projectedOrderValuePaise, 950000);
      expect(bloc.state.canSubmit, isTrue);
      expect(bloc.state.inlineError, isNull);

      // Tick INFY up to ₹2,050.00 -> 5 * 205,000 = 1,025,000 > 1,000,000 wallet!
      feed.emitTickForTest('INFY', 205000);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.liveLtpPaise, 205000);
      expect(bloc.state.projectedOrderValuePaise, 1025000);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, 'Insufficient wallet balance');

      // Tick back down to ₹2,000.00 -> exact fit -> valid again!
      feed.emitTickForTest('INFY', 200000);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.projectedOrderValuePaise, 1000000);
      expect(bloc.state.canSubmit, isTrue);
      expect(bloc.state.inlineError, isNull);
    });

    test('inline validation rejects fractional, zero, negative, and oversell inputs',
        () async {
      await holdingsRepository.upsertHolding(
        const Holding(symbol: 'SBIN', quantity: 3, totalCostPaise: 240000),
      );

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketSymbolChanged('SBIN'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.heldQuantityForSelectedSymbol, 3);

      bloc.add(const TradeTicketQuantityChanged('1.5'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, contains('whole number'));

      bloc.add(const TradeTicketQuantityChanged('0'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, contains('greater than zero'));

      bloc.add(const TradeTicketQuantityChanged('-2'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, contains('greater than zero'));

      bloc.add(const TradeTicketSideChanged(OrderSide.sell));
      bloc.add(const TradeTicketQuantityChanged('4'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, contains('Insufficient held quantity'));

      bloc.add(const TradeTicketQuantityChanged('3'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canSubmit, isTrue);
      expect(bloc.state.inlineError, isNull);
    });

    test('submits order, emits confirmation order, resets after navigation, and guards double-submit',
        () async {
      feed.emitTickForTest('ITC', 50000); // ₹500.00

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketPreFilled(symbol: 'ITC', side: OrderSide.buy));
      bloc.add(const TradeTicketQuantityChanged('10'));
      await Future<void>.delayed(Duration.zero);

      // Dispatch double-submit back-to-back -> only ONE order may execute!
      bloc.add(const TradeTicketSubmitted());
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.lastExecutedOrder, isNotNull);
      expect(bloc.state.lastExecutedOrder!.symbol, 'ITC');
      expect(bloc.state.lastExecutedOrder!.quantity, 10);
      expect(bloc.state.lastExecutedOrder!.totalValuePaise, 500000);
      expect(bloc.state.heldQuantityForSelectedSymbol, 10);
      expect(
        bloc.state.walletBalancePaise,
        kInitialWalletBalancePaise - 500000,
      );
      expect(bloc.state.recentOrders, hasLength(1));
      expect(await orderRepository.loadOrders(), hasLength(1));

      // Reset after confirmation navigation.
      bloc.add(const TradeTicketResetAfterSubmission());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.lastExecutedOrder, isNull);
      expect(bloc.state.rawQuantity, isEmpty);
      expect(bloc.state.canSubmit, isFalse);
    });
  });

  group('TradeTicketBloc subscription lifecycle', () {
    late _MockWalletRepository walletRepository;
    late _MockHoldingsRepository holdingsRepository;
    late _MockOrderRepository orderRepository;
    late _MockMarketRepository marketRepository;
    late StreamController<Wallet> walletController;
    late StreamController<List<Holding>> holdingsController;
    late StreamController<List<Order>> ordersController;
    late StreamController<Map<String, StockQuote>> quotesController;

    setUp(() {
      walletRepository = _MockWalletRepository();
      holdingsRepository = _MockHoldingsRepository();
      orderRepository = _MockOrderRepository();
      marketRepository = _MockMarketRepository();
      walletController = StreamController<Wallet>.broadcast();
      holdingsController = StreamController<List<Holding>>.broadcast();
      ordersController = StreamController<List<Order>>.broadcast();
      quotesController = StreamController<Map<String, StockQuote>>.broadcast();

      when(() => walletRepository.loadWallet()).thenAnswer(
        (_) async => const Wallet(balancePaise: kInitialWalletBalancePaise),
      );
      when(() => walletRepository.watchWallet())
          .thenAnswer((_) => walletController.stream);
      when(() => holdingsRepository.loadHoldings())
          .thenAnswer((_) async => const <Holding>[]);
      when(() => holdingsRepository.watchHoldings())
          .thenAnswer((_) => holdingsController.stream);
      when(() => orderRepository.loadOrders())
          .thenAnswer((_) async => const <Order>[]);
      when(() => orderRepository.watchOrders())
          .thenAnswer((_) => ordersController.stream);
      when(() => marketRepository.currentQuotes)
          .thenReturn(const <String, StockQuote>{});
      when(() => marketRepository.getQuote(any())).thenReturn(null);
      when(() => marketRepository.quotesStream)
          .thenAnswer((_) => quotesController.stream);
    });

    tearDown(() async {
      await walletController.close();
      await holdingsController.close();
      await ordersController.close();
      await quotesController.close();
    });

    blocTest<TradeTicketBloc, TradeTicketState>(
      'close cancels all stream subscriptions without disposing shared marketRepository',
      build: () => TradeTicketBloc(
        executeTradeOrder: ExecuteTradeOrderUseCase(
          portfolioStore: PortfolioPersistenceStore(InMemoryKeyValueStore()),
          marketRepository: marketRepository,
        ),
        walletRepository: walletRepository,
        holdingsRepository: holdingsRepository,
        orderRepository: orderRepository,
        marketRepository: marketRepository,
      ),
      act: (TradeTicketBloc bloc) async {
        bloc.add(const TradeTicketStarted());
        await Future<void>.delayed(Duration.zero);
        await bloc.close();
      },
      verify: (_) {
        expect(walletController.hasListener, isFalse);
        expect(holdingsController.hasListener, isFalse);
        expect(ordersController.hasListener, isFalse);
        expect(quotesController.hasListener, isFalse);
        verifyNever(() => marketRepository.dispose());
      },
    );
  });
}
