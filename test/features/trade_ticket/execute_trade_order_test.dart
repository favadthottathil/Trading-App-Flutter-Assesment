import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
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

class _FailingWriteKeyValueStore implements KeyValueStore {
  @override
  String? getString(String key) => null;

  @override
  Future<bool> remove(String key) async => false;

  @override
  Future<bool> setString(String key, String value) async => false;
}

class _CountingKeyValueStore implements KeyValueStore {
  final InMemoryKeyValueStore _delegate = InMemoryKeyValueStore();
  int setStringCallCount = 0;

  @override
  String? getString(String key) => _delegate.getString(key);

  @override
  Future<bool> remove(String key) => _delegate.remove(key);

  @override
  Future<bool> setString(String key, String value) {
    setStringCallCount++;
    return _delegate.setString(key, value);
  }
}

void main() {
  group('ExecuteTradeOrderUseCase', () {
    late _CountingKeyValueStore kvStore;
    late PortfolioPersistenceStore portfolioStore;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;
    late HoldingsRepositoryImpl holdingsRepository;
    late WalletRepositoryImpl walletRepository;
    late OrderRepositoryImpl orderRepository;
    late DateTime currentNow;
    late ExecuteTradeOrderUseCase useCase;

    setUp(() {
      kvStore = _CountingKeyValueStore();
      portfolioStore = PortfolioPersistenceStore(kvStore);
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(42),
      );
      marketRepository = MarketRepositoryImpl(feed: feed);
      holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(portfolioStore),
      );
      walletRepository = WalletRepositoryImpl(
        localDataSource: WalletLocalDataSource(portfolioStore),
      );
      orderRepository = OrderRepositoryImpl(
        localDataSource: OrderLocalDataSource(portfolioStore),
      );
      currentNow = DateTime.utc(2026, 12, 8, 10, 0, 0);
      useCase = ExecuteTradeOrderUseCase(
        portfolioStore: portfolioStore,
        marketRepository: marketRepository,
        now: () {
          currentNow = currentNow.add(const Duration(seconds: 1));
          return currentNow;
        },
      );
    });

    tearDown(() {
      marketRepository.dispose();
      portfolioStore.dispose();
    });

    test('Buy creates holding, averages existing holding, and deducts qty * submitLTP',
        () async {
      feed.emitTickForTest('INFY', 180000); // ₹1,800.00

      final ExecuteTradeResult firstBuy = await useCase(
        symbol: 'INFY',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(firstBuy.isSuccess, isTrue);
      final Order order1 = firstBuy.order!;
      expect(order1.symbol, 'INFY');
      expect(order1.side, OrderSide.buy);
      expect(order1.quantity, 2);
      expect(order1.executionPricePaise, 180000);
      expect(order1.totalValuePaise, 360000);
      expect(
        order1.walletBalanceAfterPaise,
        kInitialWalletBalancePaise - 360000,
      );

      // Tick price up and buy 3 more -> weighted average cost must update.
      feed.emitTickForTest('INFY', 190000); // ₹1,900.00
      final ExecuteTradeResult secondBuy = await useCase(
        symbol: 'INFY',
        side: OrderSide.buy,
        rawQuantity: '3',
      );
      expect(secondBuy.isSuccess, isTrue);
      final Order order2 = secondBuy.order!;
      expect(order2.executionPricePaise, 190000);
      expect(order2.totalValuePaise, 570000);
      expect(
        order2.walletBalanceAfterPaise,
        kInitialWalletBalancePaise - 360000 - 570000,
      );

      final List<Holding> holdings = await holdingsRepository.loadHoldings();
      expect(holdings, hasLength(1));
      expect(holdings.first.symbol, 'INFY');
      expect(holdings.first.quantity, 5);
      expect(holdings.first.totalCostPaise, 930000);
      expect(holdings.first.avgCostPaise, 186000);

      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise - 930000,
      );

      final List<Order> orders = await orderRepository.loadOrders();
      expect(orders, <Order>[order2, order1]);
    });

    test('Sell reduces holding, removes at zero, and credits wallet at submitLTP',
        () async {
      feed.emitTickForTest('RELIANCE', 300000); // ₹3,000.00
      await useCase(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        rawQuantity: '4',
      );

      // Sell 1 share at ₹3,200.00
      feed.emitTickForTest('RELIANCE', 320000);
      final ExecuteTradeResult partialSell = await useCase(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(partialSell.isSuccess, isTrue);
      expect(partialSell.order!.executionPricePaise, 320000);
      expect(partialSell.order!.totalValuePaise, 320000);

      final List<Holding> afterPartial =
          await holdingsRepository.loadHoldings();
      expect(afterPartial, hasLength(1));
      expect(afterPartial.first.quantity, 3);
      expect(afterPartial.first.totalCostPaise, 900000);

      // Sell remaining 3 shares at ₹3,100.00 -> holding removed completely.
      feed.emitTickForTest('RELIANCE', 310000);
      final ExecuteTradeResult fullSell = await useCase(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '3',
      );
      expect(fullSell.isSuccess, isTrue);
      expect(fullSell.order!.totalValuePaise, 930000);

      expect(await holdingsRepository.loadHoldings(), isEmpty);
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise - 1200000 + 320000 + 930000,
      );
    });

    test('rejects invalid quantities and unknown symbols without writing to store',
        () async {
      final List<String> invalidInputs = <String>[
        '',
        '   ',
        '1.5',
        '2.0',
        'abc',
        '0',
        '-1',
        '-10',
      ];

      for (final String raw in invalidInputs) {
        final ExecuteTradeResult result = await useCase(
          symbol: 'TCS',
          side: OrderSide.buy,
          rawQuantity: raw,
        );
        expect(result.isSuccess, isFalse, reason: 'Expected failure for "$raw"');
        expect(result.isValidationFailure, isTrue);
        expect(result.errorMessage, isNotEmpty);
      }

      final ExecuteTradeResult unknownSymbolResult = await useCase(
        symbol: 'UNKNOWN',
        side: OrderSide.buy,
        rawQuantity: '1',
      );
      expect(unknownSymbolResult.isSuccess, isFalse);
      expect(kvStore.setStringCallCount, 0);
    });

    test('rejects Buy exceeding wallet balance including submit-time upward tick race',
        () async {
      // Wallet starts at ₹5,00,000.00 (50,000,000 paise).
      // At ₹4,000.00 (400,000 paise), 125 shares = ₹5,00,000.00 (exact fit).
      feed.emitTickForTest('TCS', 400000);

      // Simulate upward tick right before submit-time transaction executes!
      feed.emitTickForTest('TCS', 400100); // 125 * 400,100 = 50,012,500 > wallet

      final ExecuteTradeResult result = await useCase(
        symbol: 'TCS',
        side: OrderSide.buy,
        rawQuantity: '125',
      );

      expect(result.isSuccess, isFalse);
      expect(result.isValidationFailure, isTrue);
      expect(result.errorMessage, contains('Insufficient wallet balance'));
      // Crucial: transaction aborted WITHOUT writing to KeyValueStore!
      expect(kvStore.setStringCallCount, 0);
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise,
      );
      expect(await holdingsRepository.loadHoldings(), isEmpty);
      expect(await orderRepository.loadOrders(), isEmpty);
    });

    test('rejects Sell exceeding held quantity without writing to store',
        () async {
      // Nothing held yet.
      final ExecuteTradeResult sellNone = await useCase(
        symbol: 'SBIN',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(sellNone.isSuccess, isFalse);
      expect(sellNone.errorMessage, contains('Insufficient held quantity'));
      expect(kvStore.setStringCallCount, 0);

      // Buy 2 shares of SBIN.
      feed.emitTickForTest('SBIN', 80000);
      await useCase(symbol: 'SBIN', side: OrderSide.buy, rawQuantity: '2');
      final int writesAfterBuy = kvStore.setStringCallCount;

      // Attempt to sell 3 shares -> aborted without write.
      final ExecuteTradeResult oversell = await useCase(
        symbol: 'SBIN',
        side: OrderSide.sell,
        rawQuantity: '3',
      );
      expect(oversell.isSuccess, isFalse);
      expect(oversell.errorMessage, contains('Insufficient held quantity'));
      expect(kvStore.setStringCallCount, writesAfterBuy);
    });

    test('concurrent Buy submissions serialize via transaction mutex without overspending',
        () async {
      // Price 300,000 paise (₹3,000). Wallet = 50,000,000 paise (₹5,00,000).
      // Each order is for 100 shares = 30,000,000 paise (₹3,00,000).
      // First succeeds (leaves ₹2,00,000); second MUST fail!
      feed.emitTickForTest('RELIANCE', 300000);

      final List<ExecuteTradeResult> results = await Future.wait<ExecuteTradeResult>(
        <Future<ExecuteTradeResult>>[
          useCase(symbol: 'RELIANCE', side: OrderSide.buy, rawQuantity: '100'),
          useCase(symbol: 'RELIANCE', side: OrderSide.buy, rawQuantity: '100'),
        ],
      );

      expect(results.where((ExecuteTradeResult r) => r.isSuccess), hasLength(1));
      expect(results.where((ExecuteTradeResult r) => !r.isSuccess), hasLength(1));
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise - 30000000,
      );
      expect(await orderRepository.loadOrders(), hasLength(1));
    });

    test('returns non-validation failure when persistence store fails to write',
        () async {
      final PortfolioPersistenceStore failingStore =
          PortfolioPersistenceStore(_FailingWriteKeyValueStore());
      addTearDown(failingStore.dispose);

      final ExecuteTradeOrderUseCase failingUseCase = ExecuteTradeOrderUseCase(
        portfolioStore: failingStore,
        marketRepository: marketRepository,
      );

      final ExecuteTradeResult result = await failingUseCase(
        symbol: 'INFY',
        side: OrderSide.buy,
        rawQuantity: '1',
      );
      expect(result.isSuccess, isFalse);
      expect(result.isValidationFailure, isFalse);
      expect(result.errorMessage, isNotEmpty);
    });
  });
}
