import 'dart:async';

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
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';

void main() {
  group('Holding, HoldingValuation, PortfolioSummary domain math', () {
    test('Holding computes avgCostPaise and round-trips PersistedHolding', () {
      const Holding holding = Holding(
        symbol: 'INFY',
        quantity: 3,
        totalCostPaise: 1000,
      );

      // 1000 / 3 = 333.33... -> 333 paise
      expect(holding.avgCostPaise, 333);

      final PersistedHolding persisted = holding.toPersisted();
      expect(
        persisted,
        const PersistedHolding(
          symbol: 'INFY',
          quantity: 3,
          totalCostPaise: 1000,
        ),
      );
      expect(Holding.fromPersisted(persisted), holding);
    });

    test('HoldingValuation computes exact profit, loss, and zero-cost safety',
        () {
      const Holding holding = Holding(
        symbol: 'RELIANCE',
        quantity: 4,
        totalCostPaise: 1000000, // avg 2500.00
      );

      final HoldingValuation gainValuation =
          HoldingValuation.fromHoldingAndPrice(
        holding: holding,
        companyName: 'Reliance Industries Ltd.',
        ltpPaise: 275000,
      );
      expect(gainValuation.investedPaise, 1000000);
      expect(gainValuation.currentValuePaise, 1100000);
      expect(gainValuation.pnlPaise, 100000);
      expect(gainValuation.pnlPercentHundredths, 1000); // +10.00%

      final HoldingValuation lossValuation =
          HoldingValuation.fromHoldingAndPrice(
        holding: holding,
        companyName: 'Reliance Industries Ltd.',
        ltpPaise: 225000,
      );
      expect(lossValuation.currentValuePaise, 900000);
      expect(lossValuation.pnlPaise, -100000);
      expect(lossValuation.pnlPercentHundredths, -1000); // -10.00%

      const Holding zeroCost = Holding(
        symbol: 'TCS',
        quantity: 1,
        totalCostPaise: 0,
      );
      final HoldingValuation zeroValuation =
          HoldingValuation.fromHoldingAndPrice(
        holding: zeroCost,
        companyName: 'TCS',
        ltpPaise: 412875,
      );
      expect(zeroValuation.pnlPercentHundredths, 0);
    });

    test('PortfolioSummary equals exact sum of valuations', () {
      expect(
        PortfolioSummary.fromValuations(const <HoldingValuation>[]),
        const PortfolioSummary.empty(),
      );

      final List<HoldingValuation> valuations = <HoldingValuation>[
        HoldingValuation.fromHoldingAndPrice(
          holding: const Holding(
            symbol: 'RELIANCE',
            quantity: 3,
            totalCostPaise: 850000,
          ),
          companyName: 'Reliance Industries Ltd.',
          ltpPaise: 294550,
        ),
        HoldingValuation.fromHoldingAndPrice(
          holding: const Holding(
            symbol: 'INFY',
            quantity: 5,
            totalCostPaise: 950000,
          ),
          companyName: 'Infosys Ltd.',
          ltpPaise: 184230,
        ),
      ];

      final PortfolioSummary summary =
          PortfolioSummary.fromValuations(valuations);
      final int expectedInvested = valuations.fold<int>(
        0,
        (int sum, HoldingValuation v) => sum + v.investedPaise,
      );
      final int expectedCurrent = valuations.fold<int>(
        0,
        (int sum, HoldingValuation v) => sum + v.currentValuePaise,
      );
      final int expectedPnl = valuations.fold<int>(
        0,
        (int sum, HoldingValuation v) => sum + v.pnlPaise,
      );

      expect(summary.totalInvestedPaise, expectedInvested);
      expect(summary.totalCurrentValuePaise, expectedCurrent);
      expect(summary.totalPnlPaise, expectedPnl);
      expect(
        summary.totalPnlPercentHundredths,
        DecimalMath.calculatePercentHundredths(expectedPnl, expectedInvested),
      );
    });
  });

  group('HoldingsRepository pure buy/sell transformations', () {
    test('applyBuyToPersistedList creates new holding and averages existing',
        () {
      final List<PersistedHolding> step1 =
          HoldingsRepository.applyBuyToPersistedList(
        const <PersistedHolding>[],
        symbol: 'INFY',
        quantity: 2,
        totalCostPaise: 360000,
      );
      expect(step1, const <PersistedHolding>[
        PersistedHolding(
          symbol: 'INFY',
          quantity: 2,
          totalCostPaise: 360000,
        ),
      ]);

      final List<PersistedHolding> step2 =
          HoldingsRepository.applyBuyToPersistedList(
        step1,
        symbol: 'TCS',
        quantity: 1,
        totalCostPaise: 412875,
      );
      expect(step2, hasLength(2));

      final List<PersistedHolding> step3 =
          HoldingsRepository.applyBuyToPersistedList(
        step2,
        symbol: 'INFY',
        quantity: 3,
        totalCostPaise: 570000,
      );
      expect(step3, const <PersistedHolding>[
        PersistedHolding(
          symbol: 'INFY',
          quantity: 5,
          totalCostPaise: 930000,
        ),
        PersistedHolding(
          symbol: 'TCS',
          quantity: 1,
          totalCostPaise: 412875,
        ),
      ]);
      expect(Holding.fromPersisted(step3.first).avgCostPaise, 186000);
    });

    test('applyBuyToPersistedList rejects invalid quantity or cost', () {
      expect(
        () => HoldingsRepository.applyBuyToPersistedList(
          const <PersistedHolding>[],
          symbol: 'INFY',
          quantity: 0,
          totalCostPaise: 1000,
        ),
        throwsArgumentError,
      );
      expect(
        () => HoldingsRepository.applyBuyToPersistedList(
          const <PersistedHolding>[],
          symbol: 'INFY',
          quantity: 1,
          totalCostPaise: -1,
        ),
        throwsArgumentError,
      );
    });

    test(
        'applySellToPersistedList prorates cost proportionally and removes at qty == 0',
        () {
      const List<PersistedHolding> initial = <PersistedHolding>[
        PersistedHolding(
          symbol: 'INFY',
          quantity: 3,
          totalCostPaise: 1001, // Odd cost to verify half-up proration
        ),
        PersistedHolding(
          symbol: 'TCS',
          quantity: 2,
          totalCostPaise: 825750,
        ),
      ];

      // Sell 1 of 3 INFY: soldCost = roundHalfUp(1001 * 1 / 3) = 334, remaining = 667.
      final List<PersistedHolding> afterPartial =
          HoldingsRepository.applySellToPersistedList(
        initial,
        symbol: 'INFY',
        sellQuantity: 1,
      );
      expect(afterPartial, const <PersistedHolding>[
        PersistedHolding(
          symbol: 'INFY',
          quantity: 2,
          totalCostPaise: 667,
        ),
        PersistedHolding(
          symbol: 'TCS',
          quantity: 2,
          totalCostPaise: 825750,
        ),
      ]);

      // Sell remaining 2 INFY -> holding removed completely.
      final List<PersistedHolding> afterFull =
          HoldingsRepository.applySellToPersistedList(
        afterPartial,
        symbol: 'INFY',
        sellQuantity: 2,
      );
      expect(afterFull, const <PersistedHolding>[
        PersistedHolding(
          symbol: 'TCS',
          quantity: 2,
          totalCostPaise: 825750,
        ),
      ]);
    });

    test('applySellToPersistedList rejects missing, oversell, or non-positive',
        () {
      const List<PersistedHolding> initial = <PersistedHolding>[
        PersistedHolding(
          symbol: 'INFY',
          quantity: 2,
          totalCostPaise: 368460,
        ),
      ];

      expect(
        () => HoldingsRepository.applySellToPersistedList(
          initial,
          symbol: 'INFY',
          sellQuantity: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => HoldingsRepository.applySellToPersistedList(
          initial,
          symbol: 'RELIANCE',
          sellQuantity: 1,
        ),
        throwsStateError,
      );
      expect(
        () => HoldingsRepository.applySellToPersistedList(
          initial,
          symbol: 'INFY',
          sellQuantity: 3,
        ),
        throwsStateError,
      );
    });
  });

  group('HoldingsRepositoryImpl & persistence across restart', () {
    test(
        'upsertHolding, removeHolding, watchHoldings, and reload across fresh store instance',
        () async {
      final InMemoryKeyValueStore kv = InMemoryKeyValueStore();
      final PortfolioPersistenceStore store1 = PortfolioPersistenceStore(kv);
      final HoldingsRepositoryImpl repo1 = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store1),
      );

      final List<List<Holding>> emitted = <List<Holding>>[];
      final StreamSubscription<List<Holding>> sub =
          repo1.watchHoldings().listen(emitted.add);

      expect(await repo1.loadHoldings(), isEmpty);

      await repo1.upsertHolding(
        const Holding(
          symbol: 'RELIANCE',
          quantity: 2,
          totalCostPaise: 589100,
        ),
      );
      await repo1.upsertHolding(
        const Holding(
          symbol: 'INFY',
          quantity: 5,
          totalCostPaise: 921150,
        ),
      );
      // Replace existing RELIANCE holding.
      await repo1.upsertHolding(
        const Holding(
          symbol: 'RELIANCE',
          quantity: 4,
          totalCostPaise: 1178200,
        ),
      );

      // Wallet-only transaction should NOT re-emit watchHoldings().
      await store1.runTransaction<void>((PortfolioSnapshot cur) {
        return (
          next: cur.copyWith(
            walletBalancePaise: kInitialWalletBalancePaise - 10000,
          ),
          result: null,
        );
      });

      await Future<void>.delayed(Duration.zero);
      expect(emitted, hasLength(3));
      expect(
        emitted.last,
        const <Holding>[
          Holding(symbol: 'RELIANCE', quantity: 4, totalCostPaise: 1178200),
          Holding(symbol: 'INFY', quantity: 5, totalCostPaise: 921150),
        ],
      );

      await repo1.removeHolding('INFY');
      await Future<void>.delayed(Duration.zero);
      expect(emitted, hasLength(4));
      expect(emitted.last, const <Holding>[
        Holding(symbol: 'RELIANCE', quantity: 4, totalCostPaise: 1178200),
      ]);

      await sub.cancel();
      store1.dispose();

      // Simulate cold restart with fresh PortfolioPersistenceStore & repository.
      final PortfolioPersistenceStore store2 = PortfolioPersistenceStore(kv);
      addTearDown(store2.dispose);
      final HoldingsRepositoryImpl repo2 = HoldingsRepositoryImpl(
        localDataSource: HoldingsLocalDataSource(store2),
      );

      expect(await repo2.loadHoldings(), const <Holding>[
        Holding(symbol: 'RELIANCE', quantity: 4, totalCostPaise: 1178200),
      ]);
    });
  });
}
