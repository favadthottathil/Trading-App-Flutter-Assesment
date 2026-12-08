import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';

class _ConfigurableKeyValueStore implements KeyValueStore {
  _ConfigurableKeyValueStore([Map<String, String>? initialValues])
      : _values = Map<String, String>.from(
          initialValues ?? const <String, String>{},
        );

  final Map<String, String> _values;
  bool shouldReturnFalseOnSet = false;
  Object? errorOnSet;
  Object? errorOnGet;
  Duration setDelay = Duration.zero;
  int activeSetCalls = 0;
  int maxConcurrentSetCalls = 0;
  int setCallCount = 0;

  @override
  String? getString(String key) {
    if (errorOnGet != null) {
      throw errorOnGet!;
    }
    return _values[key];
  }

  @override
  Future<bool> setString(String key, String value) async {
    setCallCount++;
    activeSetCalls++;
    if (activeSetCalls > maxConcurrentSetCalls) {
      maxConcurrentSetCalls = activeSetCalls;
    }
    try {
      if (setDelay > Duration.zero) {
        await Future<void>.delayed(setDelay);
      }
      if (errorOnSet != null) {
        throw errorOnSet!;
      }
      if (shouldReturnFalseOnSet) {
        return false;
      }
      _values[key] = value;
      return true;
    } finally {
      activeSetCalls--;
    }
  }

  @override
  Future<bool> remove(String key) async {
    _values.remove(key);
    return true;
  }
}

void main() {
  group('PortfolioPersistenceStore.load', () {
    test('returns initial snapshot when storage is empty', () async {
      final InMemoryKeyValueStore kv = InMemoryKeyValueStore();
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      final PortfolioSnapshot snapshot = await store.load();
      expect(snapshot, const PortfolioSnapshot.initial());
      expect(snapshot.walletBalancePaise, kInitialWalletBalancePaise);
      expect(snapshot.holdings, isEmpty);
      expect(snapshot.orders, isEmpty);
    });

    test('recovers cleanly on malformed JSON or non-map payload', () async {
      for (final String corrupt in <String>['{not valid json', '[1,2,3]', '']) {
        final InMemoryKeyValueStore kv = InMemoryKeyValueStore(
          <String, String>{kPortfolioSnapshotKey: corrupt},
        );
        final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);

        final PortfolioSnapshot snapshot = await store.load();
        expect(snapshot, const PortfolioSnapshot.initial());
        store.dispose();
      }
    });

    test('recovers cleanly on negative or invalid walletBalancePaise', () async {
      for (final Object? badBalance in <Object?>[-1, -50000000, '500', null]) {
        final InMemoryKeyValueStore kv = InMemoryKeyValueStore(
          <String, String>{
            kPortfolioSnapshotKey: jsonEncode(<String, dynamic>{
              'walletBalancePaise': badBalance,
              'holdings': <dynamic>[],
              'orders': <dynamic>[],
            }),
          },
        );
        final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);

        final PortfolioSnapshot snapshot = await store.load();
        expect(snapshot, const PortfolioSnapshot.initial());
        store.dispose();
      }
    });

    test('recovers cleanly when store.getString throws', () async {
      final _ConfigurableKeyValueStore kv = _ConfigurableKeyValueStore()
        ..errorOnGet = StateError('disk read failure');
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      final PortfolioSnapshot snapshot = await store.load();
      expect(snapshot, const PortfolioSnapshot.initial());
    });

    test('skips unknown symbols and invalid rows while keeping valid ones',
        () async {
      final DateTime createdAt = DateTime.utc(2026, 6, 1, 10, 30);
      final InMemoryKeyValueStore kv = InMemoryKeyValueStore(
        <String, String>{
          kPortfolioSnapshotKey: jsonEncode(<String, dynamic>{
            'walletBalancePaise': 44109000,
            'holdings': <dynamic>[
              <String, dynamic>{
                'symbol': 'RELIANCE',
                'quantity': 2,
                'totalCostPaise': 5891000,
              },
              <String, dynamic>{
                'symbol': 'UNKNOWN_TICKER',
                'quantity': 5,
                'totalCostPaise': 100000,
              },
              <String, dynamic>{
                'symbol': 'TCS',
                'quantity': 0,
                'totalCostPaise': 100000,
              },
              'not-a-map',
            ],
            'orders': <dynamic>[
              <String, dynamic>{
                'id': 'ord-1',
                'symbol': 'RELIANCE',
                'side': 'buy',
                'quantity': 2,
                'executionPricePaise': 294550,
                'totalValuePaise': 589100,
                'walletBalanceAfterPaise': 44109000,
                'createdAt': createdAt.toIso8601String(),
              },
              <String, dynamic>{
                'id': 'ord-bad-symbol',
                'symbol': 'FAKECO',
                'side': 'buy',
                'quantity': 1,
                'executionPricePaise': 1000,
                'totalValuePaise': 1000,
                'walletBalanceAfterPaise': 44108000,
                'createdAt': createdAt.toIso8601String(),
              },
              <String, dynamic>{
                'id': 'ord-bad-side',
                'symbol': 'TCS',
                'side': 'short',
                'quantity': 1,
                'executionPricePaise': 412875,
                'totalValuePaise': 412875,
                'walletBalanceAfterPaise': 44108000,
                'createdAt': createdAt.toIso8601String(),
              },
            ],
          }),
        },
      );

      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      final PortfolioSnapshot snapshot = await store.load();
      expect(snapshot.walletBalancePaise, 44109000);
      expect(snapshot.holdings, const <PersistedHolding>[
        PersistedHolding(
          symbol: 'RELIANCE',
          quantity: 2,
          totalCostPaise: 5891000,
        ),
      ]);
      expect(snapshot.orders, <PersistedOrder>[
        PersistedOrder(
          id: 'ord-1',
          symbol: 'RELIANCE',
          side: 'buy',
          quantity: 2,
          executionPricePaise: 294550,
          totalValuePaise: 589100,
          walletBalanceAfterPaise: 44109000,
          createdAt: createdAt,
        ),
      ]);
    });
  });

  group('PortfolioPersistenceStore.runTransaction', () {
    test('persists snapshot across instances and emits stream updates',
        () async {
      final InMemoryKeyValueStore kv = InMemoryKeyValueStore();
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      final List<PortfolioSnapshot> emitted = <PortfolioSnapshot>[];
      final StreamSubscription<PortfolioSnapshot> sub =
          store.watchSnapshot().listen(emitted.add);

      final DateTime timestamp = DateTime.utc(2026, 6, 1, 12, 0);
      final String orderId = await store.runTransaction((PortfolioSnapshot cur) {
        const int cost = 294550 * 3;
        final int nextBalance = cur.walletBalancePaise - cost;
        final PortfolioSnapshot next = cur.copyWith(
          walletBalancePaise: nextBalance,
          holdings: const <PersistedHolding>[
            PersistedHolding(
              symbol: 'RELIANCE',
              quantity: 3,
              totalCostPaise: cost,
            ),
          ],
          orders: <PersistedOrder>[
            PersistedOrder(
              id: 'ord-1',
              symbol: 'RELIANCE',
              side: 'buy',
              quantity: 3,
              executionPricePaise: 294550,
              totalValuePaise: cost,
              walletBalanceAfterPaise: nextBalance,
              createdAt: timestamp,
            ),
          ],
        );
        return (next: next, result: 'ord-1');
      });

      expect(orderId, 'ord-1');
      await Future<void>.delayed(Duration.zero);
      expect(emitted, hasLength(1));
      expect(emitted.single.walletBalancePaise, kInitialWalletBalancePaise - 883650);

      await sub.cancel();
      store.dispose();

      // Re-open with a fresh store instance reading the same KeyValueStore.
      final PortfolioPersistenceStore reloadedStore =
          PortfolioPersistenceStore(kv);
      addTearDown(reloadedStore.dispose);
      final PortfolioSnapshot reloaded = await reloadedStore.load();
      expect(reloaded, emitted.single);
    });

    test('rolls back cached state and skips stream emit when setString returns false',
        () async {
      final _ConfigurableKeyValueStore kv = _ConfigurableKeyValueStore();
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      final List<PortfolioSnapshot> emitted = <PortfolioSnapshot>[];
      final StreamSubscription<PortfolioSnapshot> sub =
          store.watchSnapshot().listen(emitted.add);
      addTearDown(sub.cancel);

      final PortfolioSnapshot initial = await store.load();
      kv.shouldReturnFalseOnSet = true;

      await expectLater(
        store.runTransaction((PortfolioSnapshot cur) {
          return (
            next: cur.copyWith(walletBalancePaise: cur.walletBalancePaise - 1000),
            result: null,
          );
        }),
        throwsStateError,
      );

      expect(await store.load(), initial);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isEmpty);

      // Subsequent successful write commits from unchanged initial state.
      kv.shouldReturnFalseOnSet = false;
      await store.runTransaction((PortfolioSnapshot cur) {
        return (
          next: cur.copyWith(walletBalancePaise: cur.walletBalancePaise - 2000),
          result: null,
        );
      });

      final PortfolioSnapshot afterRecovery = await store.load();
      expect(
        afterRecovery.walletBalancePaise,
        kInitialWalletBalancePaise - 2000,
      );
      await Future<void>.delayed(Duration.zero);
      expect(emitted, <PortfolioSnapshot>[afterRecovery]);
    });

    test('rolls back cached state when setString throws an exception', () async {
      final _ConfigurableKeyValueStore kv = _ConfigurableKeyValueStore();
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      final List<PortfolioSnapshot> emitted = <PortfolioSnapshot>[];
      final StreamSubscription<PortfolioSnapshot> sub =
          store.watchSnapshot().listen(emitted.add);
      addTearDown(sub.cancel);

      kv.errorOnSet = Exception('write I/O error');

      await expectLater(
        store.runTransaction((PortfolioSnapshot cur) {
          return (
            next: cur.copyWith(walletBalancePaise: 123),
            result: null,
          );
        }),
        throwsException,
      );

      expect(await store.load(), const PortfolioSnapshot.initial());
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isEmpty);
    });

    test('does not touch storage if mutator throws', () async {
      final _ConfigurableKeyValueStore kv = _ConfigurableKeyValueStore();
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      await expectLater(
        store.runTransaction<void>((PortfolioSnapshot cur) {
          throw ArgumentError('Insufficient funds');
        }),
        throwsArgumentError,
      );

      expect(kv.setCallCount, 0);
      expect(await store.load(), const PortfolioSnapshot.initial());
    });

    test('serializes concurrent runTransaction calls without lost updates',
        () async {
      final _ConfigurableKeyValueStore kv = _ConfigurableKeyValueStore()
        ..setDelay = const Duration(milliseconds: 5);
      final PortfolioPersistenceStore store = PortfolioPersistenceStore(kv);
      addTearDown(store.dispose);

      const int count = 10;
      const int deduction = 100000;
      final List<int> results = await Future.wait<int>(
        List<Future<int>>.generate(
          count,
          (int idx) => store.runTransaction((PortfolioSnapshot cur) {
            final int nextWallet = cur.walletBalancePaise - deduction;
            final PersistedOrder order = PersistedOrder(
              id: 'ord-$idx',
              symbol: 'TCS',
              side: 'buy',
              quantity: 1,
              executionPricePaise: deduction,
              totalValuePaise: deduction,
              walletBalanceAfterPaise: nextWallet,
              createdAt: DateTime.utc(2026, 6, 1, 9, idx),
            );
            return (
              next: cur.copyWith(
                walletBalancePaise: nextWallet,
                orders: <PersistedOrder>[...cur.orders, order],
              ),
              result: idx,
            );
          }),
        ),
      );

      expect(results, List<int>.generate(count, (int i) => i));
      expect(kv.maxConcurrentSetCalls, 1);

      final PortfolioSnapshot finalSnapshot = await store.load();
      expect(
        finalSnapshot.walletBalancePaise,
        kInitialWalletBalancePaise - (count * deduction),
      );
      expect(finalSnapshot.orders, hasLength(count));
    });
  });

  group('PersistedHolding & PersistedOrder JSON validation', () {
    test('PersistedHolding.fromJson validates fields', () {
      expect(
        () => PersistedHolding.fromJson(const <String, dynamic>{
          'symbol': 'INVALID',
          'quantity': 1,
          'totalCostPaise': 100,
        }),
        throwsFormatException,
      );
      expect(
        () => PersistedHolding.fromJson(const <String, dynamic>{
          'symbol': 'INFY',
          'quantity': 0,
          'totalCostPaise': 100,
        }),
        throwsFormatException,
      );
      expect(
        () => PersistedHolding.fromJson(const <String, dynamic>{
          'symbol': 'INFY',
          'quantity': 1,
          'totalCostPaise': -1,
        }),
        throwsFormatException,
      );
    });

    test('PersistedOrder.fromJson validates fields', () {
      final Map<String, dynamic> valid = <String, dynamic>{
        'id': 'o1',
        'symbol': 'INFY',
        'side': 'sell',
        'quantity': 2,
        'executionPricePaise': 184230,
        'totalValuePaise': 368460,
        'walletBalanceAfterPaise': 50000000,
        'createdAt': '2026-06-01T10:00:00.000Z',
      };

      expect(PersistedOrder.fromJson(valid).symbol, 'INFY');

      expect(
        () => PersistedOrder.fromJson(<String, dynamic>{...valid, 'id': ''}),
        throwsFormatException,
      );
      expect(
        () => PersistedOrder.fromJson(
          <String, dynamic>{...valid, 'symbol': 'NOPE'},
        ),
        throwsFormatException,
      );
      expect(
        () => PersistedOrder.fromJson(
          <String, dynamic>{...valid, 'side': 'hold'},
        ),
        throwsFormatException,
      );
      expect(
        () => PersistedOrder.fromJson(
          <String, dynamic>{...valid, 'executionPricePaise': 0},
        ),
        throwsFormatException,
      );
      expect(
        () => PersistedOrder.fromJson(
          <String, dynamic>{...valid, 'createdAt': 'not-a-date'},
        ),
        throwsFormatException,
      );
    });
  });
}
