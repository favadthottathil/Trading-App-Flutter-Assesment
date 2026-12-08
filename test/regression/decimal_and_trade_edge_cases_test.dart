import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';
import 'package:trading_app/features/holdings/domain/entities/portfolio_summary.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';

void main() {
  group('DecimalMath boundary and formatting regression tests', () {
    test('parseQuantity rejects scientific notation and edge invalid strings',
        () {
      for (final String input in <String>[
        '1e2',
        '1E2',
        '2.0',
        '+5',
        ' 1.5 ',
        '99999999999999999999999999',
      ]) {
        final QuantityParseResult result = DecimalMath.parseQuantity(input);
        expect(result.isValid, isFalse, reason: 'Expected invalid for "$input"');
        expect(
          result.error,
          QuantityValidationError.nonInteger,
          reason: 'Expected nonInteger for "$input"',
        );
      }

      final QuantityParseResult trimmedValid = DecimalMath.parseQuantity(' 5 ');
      expect(trimmedValid.isValid, isTrue);
      expect(trimmedValid.quantity, 5);
    });

    test('formatRupees formats large crore amounts and int64 min safely', () {
      // 1 crore = ₹1,00,00,000.00 = 1,000,000,000 paise
      expect(DecimalMath.formatRupees(1000000000), '₹1,00,00,000.00');
      // 100 crore = ₹1,00,00,00,000.00 = 100,000,000,000 paise
      expect(DecimalMath.formatRupees(100000000000), '₹1,00,00,00,000.00');
      // Minimum signed 64-bit integer (-2^63) without abs() overflow
      expect(
        DecimalMath.formatRupees(-9223372036854775808),
        '-₹92,23,37,20,36,85,47,758.08',
      );
    });

    test('zero-denominator P&L % returns 0 across DecimalMath and domain entities',
        () {
      expect(DecimalMath.calculatePercentHundredths(50000, 0), 0);
      expect(DecimalMath.calculatePercentHundredths(-50000, 0), 0);

      const Holding zeroCost = Holding(
        symbol: 'INFY',
        quantity: 3,
        totalCostPaise: 0,
      );
      final HoldingValuation valuation = HoldingValuation.fromHoldingAndPrice(
        holding: zeroCost,
        companyName: 'Infosys Ltd.',
        ltpPaise: 184230,
      );
      expect(valuation.pnlPaise, 552690);
      expect(valuation.pnlPercentHundredths, 0);

      final PortfolioSummary summary =
          PortfolioSummary.fromValuations(<HoldingValuation>[valuation]);
      expect(summary.totalInvestedPaise, 0);
      expect(summary.totalPnlPaise, 552690);
      expect(summary.totalPnlPercentHundredths, 0);
    });
  });

  group('ExecuteTradeOrderUseCase odd-paisa and extreme quantity edge cases',
      () {
    late InMemoryKeyValueStore kvStore;
    late PortfolioPersistenceStore portfolioStore;
    late MockMarketDataFeed feed;
    late MarketRepositoryImpl marketRepository;
    late HoldingsRepositoryImpl holdingsRepository;
    late ExecuteTradeOrderUseCase useCase;
    late DateTime clock;

    setUp(() {
      kvStore = InMemoryKeyValueStore();
      portfolioStore = PortfolioPersistenceStore(kvStore);
      feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 5,
        random: math.Random(101),
      );
      marketRepository = MarketRepositoryImpl(feed: feed);
      holdingsRepository = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(portfolioStore),
      );
      clock = DateTime.utc(2026, 12, 8, 9, 30, 0);
      useCase = ExecuteTradeOrderUseCase(
        portfolioStore: portfolioStore,
        marketRepository: marketRepository,
        now: () {
          clock = clock.add(const Duration(seconds: 1));
          return clock;
        },
      );
    });

    tearDown(() {
      marketRepository.dispose();
      portfolioStore.dispose();
    });

    test(
        'odd-paisa multi-buy, partial sells, and sell-to-zero preserve exact cost-basis and wallet conservation',
        () async {
      // Buy 1 @ 10001 paise -> cost 10001
      feed.emitTickForTest('ITC', 10001);
      final ExecuteTradeResult buy1 = await useCase(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: ' 1 ',
      );
      expect(buy1.isSuccess, isTrue);

      // Buy 2 @ 10002 paise -> total qty 3, totalCost 30005, avgCost roundHalfUp(30005/3) = 10002
      feed.emitTickForTest('ITC', 10002);
      final ExecuteTradeResult buy2 = await useCase(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(buy2.isSuccess, isTrue);

      List<Holding> holdings = await holdingsRepository.loadHoldings();
      expect(holdings.single.quantity, 3);
      expect(holdings.single.totalCostPaise, 30005);
      expect(holdings.single.avgCostPaise, 10002);

      // Partial sell 1 @ 10503 -> soldCost = roundHalfUp(30005 * 1 / 3) = 10002, remaining = 20003
      feed.emitTickForTest('ITC', 10503);
      final ExecuteTradeResult sell1 = await useCase(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(sell1.isSuccess, isTrue);

      holdings = await holdingsRepository.loadHoldings();
      expect(holdings.single.quantity, 2);
      expect(holdings.single.totalCostPaise, 20003);
      expect(holdings.single.avgCostPaise, 10002);

      // Partial sell 1 @ 9997 -> soldCost = roundHalfUp(20003 * 1 / 2) = 10002, remaining = 10001
      feed.emitTickForTest('ITC', 9997);
      final ExecuteTradeResult sell2 = await useCase(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(sell2.isSuccess, isTrue);

      holdings = await holdingsRepository.loadHoldings();
      expect(holdings.single.quantity, 1);
      expect(holdings.single.totalCostPaise, 10001);
      expect(holdings.single.avgCostPaise, 10001);

      // Sell remaining 1 @ 10205 -> holding removed completely
      feed.emitTickForTest('ITC', 10205);
      final ExecuteTradeResult sell3 = await useCase(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(sell3.isSuccess, isTrue);
      expect(await holdingsRepository.loadHoldings(), isEmpty);

      final int expectedWallet = kInitialWalletBalancePaise -
          10001 -
          (2 * 10002) +
          10503 +
          9997 +
          10205;
      expect(
        (await portfolioStore.load()).walletBalancePaise,
        expectedWallet,
      );
    });

    test('rejects +5, 1e2, and BigInt-overflow quantity without writing',
        () async {
      for (final String invalid in <String>[
        '+5',
        '1e2',
        '2.0',
        '10000000000000000',
      ]) {
        final ExecuteTradeResult result = await useCase(
          symbol: 'RELIANCE',
          side: OrderSide.buy,
          rawQuantity: invalid,
        );
        expect(result.isSuccess, isFalse, reason: 'Expected failure for "$invalid"');
        expect(result.isValidationFailure, isTrue);
      }

      expect(kvStore.values, isEmpty);
    });
  });
}
