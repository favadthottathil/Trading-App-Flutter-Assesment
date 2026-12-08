import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/order_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/wallet_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/order_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/wallet_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';

void main() {
  group('Order entity & Wallet/Order repositories', () {
    test('Order round-trips PersistedOrder accurately', () {
      final DateTime createdAt = DateTime.utc(2026, 12, 8, 12, 30, 0);
      final Order order = Order(
        id: 'ORD-101',
        symbol: 'INFY',
        side: OrderSide.sell,
        quantity: 7,
        executionPricePaise: 185000,
        totalValuePaise: 1295000,
        walletBalanceAfterPaise: 51295000,
        createdAt: createdAt,
      );

      final PersistedOrder persisted = order.toPersisted();
      expect(persisted.side, 'sell');
      expect(Order.fromPersisted(persisted), order);
    });

    test('Wallet & Order history persist across restart and emit distinct updates',
        () async {
      final InMemoryKeyValueStore kv = InMemoryKeyValueStore();
      final PortfolioPersistenceStore store1 = PortfolioPersistenceStore(kv);
      final WalletRepositoryImpl walletRepo1 = WalletRepositoryImpl(
        localDataSource: WalletLocalDataSource(store1),
      );
      final OrderRepositoryImpl orderRepo1 = OrderRepositoryImpl(
        localDataSource: OrderLocalDataSource(store1),
      );
      final MockMarketDataFeed feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(9),
      );
      final MarketRepositoryImpl marketRepo = MarketRepositoryImpl(feed: feed);
      addTearDown(marketRepo.dispose);

      DateTime clock = DateTime.utc(2026, 12, 8, 9, 0, 0);
      final ExecuteTradeOrderUseCase executeUseCase = ExecuteTradeOrderUseCase(
        portfolioStore: store1,
        marketRepository: marketRepo,
        now: () {
          clock = clock.add(const Duration(seconds: 5));
          return clock;
        },
      );

      expect(
        (await walletRepo1.loadWallet()).balancePaise,
        kInitialWalletBalancePaise,
      );
      expect(await orderRepo1.loadOrders(), isEmpty);

      final List<Wallet> walletEvents = <Wallet>[];
      final List<List<Order>> orderEvents = <List<Order>>[];
      final StreamSubscription<Wallet> walletSub =
          walletRepo1.watchWallet().listen(walletEvents.add);
      final StreamSubscription<List<Order>> orderSub =
          orderRepo1.watchOrders().listen(orderEvents.add);

      feed.emitTickForTest('RELIANCE', 290000);
      final ExecuteTradeResult buyRes = await executeUseCase(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        rawQuantity: '5',
      );
      expect(buyRes.isSuccess, isTrue);

      feed.emitTickForTest('RELIANCE', 300000);
      final ExecuteTradeResult sellRes = await executeUseCase(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '2',
      );
      expect(sellRes.isSuccess, isTrue);

      // Holdings-only mutation should NOT emit duplicate wallet/order events.
      await store1.runTransaction<void>((PortfolioSnapshot cur) {
        return (
          next: cur.copyWith(
            holdings: const <PersistedHolding>[
              PersistedHolding(
                symbol: 'RELIANCE',
                quantity: 3,
                totalCostPaise: 870000,
              ),
            ],
          ),
          result: null,
        );
      });

      await Future<void>.delayed(Duration.zero);

      expect(walletEvents, hasLength(2));
      expect(
        walletEvents.last.balancePaise,
        kInitialWalletBalancePaise - 1450000 + 600000,
      );
      expect(orderEvents, hasLength(2));
      // Newest first!
      expect(orderEvents.last, <Order>[sellRes.order!, buyRes.order!]);

      await walletSub.cancel();
      await orderSub.cancel();
      store1.dispose();

      // Simulate cold restart with fresh PortfolioPersistenceStore over same KV store.
      final PortfolioPersistenceStore store2 = PortfolioPersistenceStore(kv);
      addTearDown(store2.dispose);
      final WalletRepositoryImpl walletRepo2 = WalletRepositoryImpl(
        localDataSource: WalletLocalDataSource(store2),
      );
      final OrderRepositoryImpl orderRepo2 = OrderRepositoryImpl(
        localDataSource: OrderLocalDataSource(store2),
      );

      expect(
        (await walletRepo2.loadWallet()).balancePaise,
        kInitialWalletBalancePaise - 1450000 + 600000,
      );
      expect(
        await orderRepo2.loadOrders(),
        <Order>[sellRes.order!, buyRes.order!],
      );
    });
  });
}
