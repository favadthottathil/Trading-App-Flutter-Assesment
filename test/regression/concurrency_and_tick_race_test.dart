import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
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
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_state.dart';

class _ConfigurableKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = <String, String>{};
  bool returnFalseOnSet = false;
  Object? throwOnSet;
  int setCallCount = 0;

  @override
  String? getString(String key) => _values[key];

  @override
  Future<bool> remove(String key) async {
    _values.remove(key);
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    setCallCount++;
    if (throwOnSet != null) {
      throw throwOnSet!;
    }
    if (returnFalseOnSet) {
      return false;
    }
    _values[key] = value;
    return true;
  }
}

void main() {
  group('TradeTicketBloc concurrency & tick-race regression tests', () {
    late _ConfigurableKeyValueStore kv;
    late PortfolioPersistenceStore store;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;
    late WalletRepositoryImpl walletRepository;
    late HoldingsRepositoryImpl holdingsRepository;
    late OrderRepositoryImpl orderRepository;
    late ExecuteTradeOrderUseCase executeUseCase;

    setUp(() {
      kv = _ConfigurableKeyValueStore();
      store = PortfolioPersistenceStore(kv);
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(55),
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
        'upward LTP tick right before TradeTicketSubmitted aborts Buy and updates live state',
        () async {
      // Wallet = ₹5,00,000.00 (50,000,000 paise).
      // 125 * ₹4,000.00 (400,000 paise) = ₹5,00,000.00 -> valid initially.
      feed.emitTickForTest('TCS', 400000);

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketPreFilled(symbol: 'TCS', side: OrderSide.buy));
      bloc.add(const TradeTicketQuantityChanged('125'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.canSubmit, isTrue);

      // Simulate upward tick right at submit time before bloc processes tick event.
      feed.emitTickForTest('TCS', 400100);
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, TradeTicketStatus.failure);
      expect(bloc.state.isSubmitting, isFalse);
      expect(bloc.state.lastExecutedOrder, isNull);
      expect(bloc.state.liveLtpPaise, 400100);
      expect(bloc.state.canSubmit, isFalse);
      expect(bloc.state.inlineError, 'Insufficient wallet balance');
      expect(kv.setCallCount, 0);
      expect(await orderRepository.loadOrders(), isEmpty);
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise,
      );
    });

    test(
        'persistence failure (false or throw) rolls back TradeTicketBloc and recovers on retry',
        () async {
      feed.emitTickForTest('ITC', 50000);

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(const TradeTicketPreFilled(symbol: 'ITC', side: OrderSide.buy));
      bloc.add(const TradeTicketQuantityChanged('4'));
      await Future<void>.delayed(Duration.zero);

      // 1. KeyValueStore.setString returns false -> failure, no state mutation.
      kv.returnFalseOnSet = true;
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, TradeTicketStatus.failure);
      expect(bloc.state.isSubmitting, isFalse);
      expect(bloc.state.lastExecutedOrder, isNull);
      expect(
        bloc.state.inlineError,
        'Failed to execute order. Please try again.',
      );
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise,
      );
      expect(await holdingsRepository.loadHoldings(), isEmpty);

      // 2. KeyValueStore.setString throws -> failure, no state mutation.
      kv.returnFalseOnSet = false;
      kv.throwOnSet = StateError('disk full');
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, TradeTicketStatus.failure);
      expect(bloc.state.isSubmitting, isFalse);
      expect(await orderRepository.loadOrders(), isEmpty);

      // 3. Storage recovers -> retry succeeds cleanly.
      kv.throwOnSet = null;
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, TradeTicketStatus.ready);
      expect(bloc.state.lastExecutedOrder, isNotNull);
      expect(bloc.state.walletBalancePaise, kInitialWalletBalancePaise - 200000);
      expect(await orderRepository.loadOrders(), hasLength(1));
    });

    test('rapid double-submit executes at most one order on success', () async {
      feed.emitTickForTest('RELIANCE', 300000);

      final TradeTicketBloc bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const TradeTicketStarted());
      bloc.add(
        const TradeTicketPreFilled(symbol: 'RELIANCE', side: OrderSide.buy),
      );
      bloc.add(const TradeTicketQuantityChanged('10'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const TradeTicketSubmitted());
      bloc.add(const TradeTicketSubmitted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(kv.setCallCount, 1);
      expect(await orderRepository.loadOrders(), hasLength(1));
      expect(
        (await walletRepository.loadWallet()).balancePaise,
        kInitialWalletBalancePaise - 3000000,
      );
    });
  });

  group('HoldingsBloc simultaneous holding + quote update regression tests',
      () {
    test(
        'interleaved holding mutations and market ticks preserve summary == sum(rows) on every emission',
        () async {
      final PortfolioPersistenceStore store =
          PortfolioPersistenceStore(InMemoryKeyValueStore());
      final HoldingsRepositoryImpl holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store),
      );
      final MockMarketDataFeed feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(77),
      );
      final MarketRepositoryImpl marketRepository =
          MarketRepositoryImpl(feed: feed);
      final HoldingsBloc bloc = HoldingsBloc(
        holdingsRepository: holdingsRepository,
        marketRepository: marketRepository,
      );

      addTearDown(() async {
        await bloc.close();
        marketRepository.dispose();
        store.dispose();
      });

      final List<HoldingsState> emitted = <HoldingsState>[];
      final StreamSubscription<HoldingsState> sub =
          bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const HoldingsStarted());
      await Future<void>.delayed(Duration.zero);

      // Dispatch simultaneous holding upserts/removals and quote ticks.
      await Future.wait<void>(<Future<void>>[
        holdingsRepository.upsertHolding(
          const Holding(
            symbol: 'RELIANCE',
            quantity: 3,
            totalCostPaise: 870000,
          ),
        ),
        Future<void>(() => feed.emitTickForTest('RELIANCE', 301000)),
        holdingsRepository.upsertHolding(
          const Holding(
            symbol: 'INFY',
            quantity: 5,
            totalCostPaise: 900000,
          ),
        ),
        Future<void>(() => feed.emitTickForTest('INFY', 185000)),
        holdingsRepository.removeHolding('RELIANCE'),
        Future<void>(() => feed.emitTickForTest('INFY', 189000)),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(emitted, isNotEmpty);
      for (final HoldingsState state in emitted) {
        int invested = 0;
        int current = 0;
        int pnl = 0;
        for (final HoldingValuation v in state.valuationsBySymbol.values) {
          invested += v.investedPaise;
          current += v.currentValuePaise;
          pnl += v.pnlPaise;
        }
        expect(state.summary.totalInvestedPaise, invested);
        expect(state.summary.totalCurrentValuePaise, current);
        expect(state.summary.totalPnlPaise, pnl);
        expect(state.sortedSymbols.length, state.valuationsBySymbol.length);
      }

      expect(bloc.state.sortedSymbols, const <String>['INFY']);
      expect(bloc.state.valuationFor('INFY')!.ltpPaise, 189000);
    });
  });
}
