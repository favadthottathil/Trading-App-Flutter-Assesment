import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/features/watchlist/data/datasources/watchlist_local_data_source.dart';
import 'package:trading_app/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';

void main() {
  group('Watchlist.fromJson', () {
    test('validates symbols against kMarketStockBySymbol and deduplicates preserving order',
        () {
      final Watchlist parsed = Watchlist.fromJson(<String, dynamic>{
        'id': 'wl-1',
        'name': '  Tech & Banks  ',
        'symbols': <dynamic>[
          'INFY',
          'UNKNOWN_TICKER',
          'TCS',
          'INFY',
          123,
          'RELIANCE',
          'TCS',
        ],
        'createdAt': '2026-06-01T09:00:00.000Z',
        'updatedAt': '2026-06-01T09:30:00.000Z',
      });

      expect(parsed.id, 'wl-1');
      expect(parsed.name, 'Tech & Banks');
      expect(parsed.symbols, const <String>['INFY', 'TCS', 'RELIANCE']);
    });
  });

  group('WatchlistRepositoryImpl', () {
    test('seeds Primary watchlist on first launch and sets initialized + active flags',
        () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final DateTime fixedNow = DateTime.utc(2026, 6, 1, 9, 15);
      final WatchlistLocalDataSource dataSource = WatchlistLocalDataSource(
        store,
        now: () => fixedNow,
      );
      final WatchlistRepositoryImpl repository =
          WatchlistRepositoryImpl(dataSource);

      final List<Watchlist> watchlists = await repository.loadWatchlists();
      final String? activeId = await repository.loadActiveWatchlistId();

      expect(watchlists, hasLength(1));
      expect(watchlists.single.id, kDefaultWatchlistId);
      expect(watchlists.single.name, 'Primary');
      expect(
        watchlists.single.symbols,
        const <String>['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'ICICIBANK'],
      );
      expect(activeId, kDefaultWatchlistId);
      expect(store.getString(kWatchlistInitializedKey), 'true');
      expect(store.getString(kActiveWatchlistIdKey), kDefaultWatchlistId);
      expect(store.getString(kWatchlistsStorageKey), isNotNull);
    });

    test('persists multiple watchlists and active watchlist ID across restart',
        () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final DateTime t1 = DateTime.utc(2026, 6, 1, 9, 15);
      final DateTime t2 = DateTime.utc(2026, 6, 1, 9, 20);

      final WatchlistRepositoryImpl firstSession = WatchlistRepositoryImpl(
        WatchlistLocalDataSource(store, now: () => t1),
      );
      final List<Watchlist> initial = await firstSession.loadWatchlists();
      final Watchlist secondary = Watchlist(
        id: 'wl-2',
        name: 'Banks',
        symbols: const <String>['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
        createdAt: t2,
        updatedAt: t2,
      );

      await firstSession.saveWatchlists(<Watchlist>[...initial, secondary]);
      await firstSession.saveActiveWatchlistId(secondary.id);

      // Simulate cold restart with fresh data source & repository over same store.
      final WatchlistRepositoryImpl restartedSession = WatchlistRepositoryImpl(
        WatchlistLocalDataSource(store),
      );
      final List<Watchlist> loaded = await restartedSession.loadWatchlists();
      final String? activeId = await restartedSession.loadActiveWatchlistId();

      expect(loaded, hasLength(2));
      expect(loaded[0].name, 'Primary');
      expect(loaded[1], secondary);
      expect(activeId, 'wl-2');
    });

    test('preserves empty [] across restart after deleting all watchlists',
        () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final WatchlistRepositoryImpl firstSession = WatchlistRepositoryImpl(
        WatchlistLocalDataSource(store),
      );

      await firstSession.loadWatchlists();
      await firstSession.saveWatchlists(const <Watchlist>[]);
      await firstSession.saveActiveWatchlistId(null);

      final WatchlistRepositoryImpl restartedSession = WatchlistRepositoryImpl(
        WatchlistLocalDataSource(store),
      );
      final List<Watchlist> loaded = await restartedSession.loadWatchlists();
      final String? activeId = await restartedSession.loadActiveWatchlistId();

      expect(loaded, isEmpty);
      expect(activeId, isNull);
      expect(store.getString(kWatchlistInitializedKey), 'true');
    });

    test('safely recovers on malformed JSON without throwing', () async {
      for (final String corrupt in <String>['{bad-json', '{"a": 1}', '']) {
        final InMemoryKeyValueStore store = InMemoryKeyValueStore(
          <String, String>{
            kWatchlistInitializedKey: 'true',
            kWatchlistsStorageKey: corrupt,
          },
        );
        final WatchlistRepositoryImpl repository = WatchlistRepositoryImpl(
          WatchlistLocalDataSource(store),
        );

        final List<Watchlist> loaded = await repository.loadWatchlists();
        expect(loaded, isEmpty);
      }
    });

    test('skips corrupted watchlist entries and unknown stock symbols on load',
        () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore(
        <String, String>{
          kWatchlistInitializedKey: 'true',
          kWatchlistsStorageKey: jsonEncode(<dynamic>[
            'not-a-map',
            <String, dynamic>{
              'id': '',
              'name': 'Missing Id',
              'symbols': <String>['INFY'],
              'createdAt': '2026-06-01T09:00:00.000Z',
              'updatedAt': '2026-06-01T09:00:00.000Z',
            },
            <String, dynamic>{
              'id': 'wl-valid',
              'name': 'Valid',
              'symbols': <String>['INFY', 'FAKE_STOCK', 'TCS', 'INFY'],
              'createdAt': '2026-06-01T09:00:00.000Z',
              'updatedAt': '2026-06-01T09:00:00.000Z',
            },
            <String, dynamic>{
              'id': 'wl-bad-date',
              'name': 'Bad Date',
              'symbols': <String>['RELIANCE'],
              'createdAt': 'invalid-date',
              'updatedAt': '2026-06-01T09:00:00.000Z',
            },
          ]),
        },
      );
      final WatchlistRepositoryImpl repository = WatchlistRepositoryImpl(
        WatchlistLocalDataSource(store),
      );

      final List<Watchlist> loaded = await repository.loadWatchlists();
      expect(loaded, hasLength(1));
      expect(loaded.single.id, 'wl-valid');
      expect(loaded.single.symbols, const <String>['INFY', 'TCS']);
    });
  });
}
