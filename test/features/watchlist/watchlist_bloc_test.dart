import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';
import 'package:trading_app/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_state.dart';

class _MockWatchlistRepository extends Mock implements WatchlistRepository {}

void main() {
  late _MockWatchlistRepository repository;
  final DateTime t0 = DateTime.utc(2026, 6, 1, 9, 15);
  final DateTime t1 = DateTime.utc(2026, 6, 1, 9, 20);

  late Watchlist primaryWatchlist;
  late Watchlist secondaryWatchlist;

  setUp(() {
    repository = _MockWatchlistRepository();
    primaryWatchlist = Watchlist(
      id: 'primary',
      name: 'Primary',
      symbols: const <String>['RELIANCE', 'TCS', 'INFY', 'HDFCBANK'],
      createdAt: t0,
      updatedAt: t0,
    );
    secondaryWatchlist = Watchlist(
      id: 'banks',
      name: 'Banks',
      symbols: const <String>['HDFCBANK', 'ICICIBANK'],
      createdAt: t0,
      updatedAt: t0,
    );

    when(() => repository.loadWatchlists())
        .thenAnswer((_) async => <Watchlist>[primaryWatchlist, secondaryWatchlist]);
    when(() => repository.loadActiveWatchlistId())
        .thenAnswer((_) async => 'primary');
    when(() => repository.saveWatchlists(any())).thenAnswer((_) async {});
    when(() => repository.saveActiveWatchlistId(any()))
        .thenAnswer((_) async {});
  });

  group('WatchlistBloc', () {
    blocTest<WatchlistBloc, WatchlistState>(
      'loads watchlists and activeWatchlistId on WatchlistLoadRequested',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      act: (WatchlistBloc bloc) => bloc.add(const WatchlistLoadRequested()),
      expect: () => <WatchlistState>[
        const WatchlistState(status: WatchlistStatus.loading),
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[primaryWatchlist, secondaryWatchlist],
          activeWatchlistId: 'primary',
        ),
      ],
      verify: (_) {
        verify(() => repository.loadWatchlists()).called(1);
        verify(() => repository.loadActiveWatchlistId()).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'creates valid watchlist, selects it, and rejects blank/whitespace-only names',
      build: () => WatchlistBloc(
        repository: repository,
        now: () => t1,
        idGenerator: () => 'wl-new',
      ),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) {
        bloc.add(const WatchlistCreated('   '));
        bloc.add(const WatchlistCreated('  Midcaps  '));
      },
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[primaryWatchlist],
          activeWatchlistId: 'primary',
          errorMessage: 'Watchlist name cannot be empty',
        ),
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist,
            Watchlist(
              id: 'wl-new',
              name: 'Midcaps',
              symbols: const <String>[],
              createdAt: t1,
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'wl-new',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(any())).called(1);
        verify(() => repository.saveActiveWatchlistId('wl-new')).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'renames watchlist and rejects blank/whitespace-only names without mutating',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) {
        bloc.add(
          const WatchlistRenamed(watchlistId: 'primary', newName: '  \t  '),
        );
        bloc.add(
          const WatchlistRenamed(
            watchlistId: 'primary',
            newName: '  Core Holdings  ',
          ),
        );
      },
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[primaryWatchlist],
          activeWatchlistId: 'primary',
          errorMessage: 'Watchlist name cannot be empty',
        ),
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(name: 'Core Holdings', updatedAt: t1),
          ],
          activeWatchlistId: 'primary',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(any())).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'deletes active watchlist and falls back to next/previous remaining watchlist',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist, secondaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) =>
          bloc.add(const WatchlistDeleted('primary')),
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[secondaryWatchlist],
          activeWatchlistId: 'banks',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(<Watchlist>[secondaryWatchlist]))
            .called(1);
        verify(() => repository.saveActiveWatchlistId('banks')).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'deletes last remaining watchlist and emits empty list with null activeWatchlistId',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) =>
          bloc.add(const WatchlistDeleted('primary')),
      expect: () => const <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[],
          activeWatchlistId: null,
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(const <Watchlist>[])).called(1);
        verify(() => repository.saveActiveWatchlistId(null)).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'adds valid stock once (duplicate add is idempotent) and ignores unknown symbol',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) {
        bloc.add(
          const WatchlistStockAdded(watchlistId: 'primary', symbol: 'SBIN'),
        );
        bloc.add(
          const WatchlistStockAdded(watchlistId: 'primary', symbol: 'SBIN'),
        );
        bloc.add(
          const WatchlistStockAdded(
            watchlistId: 'primary',
            symbol: 'UNKNOWN_CO',
          ),
        );
      },
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(
              symbols: const <String>[
                'RELIANCE',
                'TCS',
                'INFY',
                'HDFCBANK',
                'SBIN',
              ],
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'primary',
        ),
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(
              symbols: const <String>[
                'RELIANCE',
                'TCS',
                'INFY',
                'HDFCBANK',
                'SBIN',
              ],
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'primary',
          errorMessage: 'Unknown stock symbol: UNKNOWN_CO',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(any())).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'removes stock and persists immediately',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) => bloc.add(
        const WatchlistStockRemoved(watchlistId: 'primary', symbol: 'TCS'),
      ),
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(
              symbols: const <String>['RELIANCE', 'INFY', 'HDFCBANK'],
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'primary',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(any())).called(1);
      },
    );

    blocTest<WatchlistBloc, WatchlistState>(
      'reorders stocks normalizing newIndex > oldIndex and clamping bounds',
      build: () => WatchlistBloc(repository: repository, now: () => t1),
      seed: () => WatchlistState(
        status: WatchlistStatus.loaded,
        watchlists: <Watchlist>[primaryWatchlist],
        activeWatchlistId: 'primary',
      ),
      act: (WatchlistBloc bloc) {
        // Move index 0 ('RELIANCE') to newIndex 3 -> normalized index 2.
        bloc.add(
          const WatchlistStocksReordered(
            watchlistId: 'primary',
            oldIndex: 0,
            newIndex: 3,
          ),
        );
        // Move index 3 ('HDFCBANK') to index 0.
        bloc.add(
          const WatchlistStocksReordered(
            watchlistId: 'primary',
            oldIndex: 3,
            newIndex: 0,
          ),
        );
      },
      expect: () => <WatchlistState>[
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(
              symbols: const <String>['TCS', 'INFY', 'RELIANCE', 'HDFCBANK'],
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'primary',
        ),
        WatchlistState(
          status: WatchlistStatus.loaded,
          watchlists: <Watchlist>[
            primaryWatchlist.copyWith(
              symbols: const <String>['HDFCBANK', 'TCS', 'INFY', 'RELIANCE'],
              updatedAt: t1,
            ),
          ],
          activeWatchlistId: 'primary',
        ),
      ],
      verify: (_) {
        verify(() => repository.saveWatchlists(any())).called(2);
      },
    );
  });
}
