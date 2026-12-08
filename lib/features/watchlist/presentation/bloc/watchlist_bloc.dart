import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';
import 'package:trading_app/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_state.dart';

class WatchlistBloc extends Bloc<WatchlistEvent, WatchlistState> {
  WatchlistBloc({
    required WatchlistRepository repository,
    DateTime Function()? now,
    String Function()? idGenerator,
  })  : _repository = repository,
        _now = now ?? DateTime.now,
        _idGenerator = idGenerator,
        super(const WatchlistState()) {
    on<WatchlistEvent>(
      _onEvent,
      transformer: sequential<WatchlistEvent>(),
    );
  }

  final WatchlistRepository _repository;
  final DateTime Function() _now;
  final String Function()? _idGenerator;
  int _idCounter = 0;

  Future<void> _onEvent(
    WatchlistEvent event,
    Emitter<WatchlistState> emit,
  ) async {
    switch (event) {
      case WatchlistLoadRequested():
        await _onLoadRequested(emit);
      case WatchlistSelected():
        await _onSelected(event, emit);
      case WatchlistCreated():
        await _onCreated(event, emit);
      case WatchlistRenamed():
        await _onRenamed(event, emit);
      case WatchlistDeleted():
        await _onDeleted(event, emit);
      case WatchlistStockAdded():
        await _onStockAdded(event, emit);
      case WatchlistStockRemoved():
        await _onStockRemoved(event, emit);
      case WatchlistStocksReordered():
        await _onStocksReordered(event, emit);
    }
  }

  Future<void> _onLoadRequested(Emitter<WatchlistState> emit) async {
    emit(
      state.copyWith(
        status: WatchlistStatus.loading,
        clearErrorMessage: true,
      ),
    );
    try {
      final List<Watchlist> watchlists = await _repository.loadWatchlists();
      final String? storedActiveId = await _repository.loadActiveWatchlistId();

      final String? resolvedActiveId;
      if (watchlists.isEmpty) {
        resolvedActiveId = null;
      } else if (storedActiveId != null &&
          watchlists.any((Watchlist w) => w.id == storedActiveId)) {
        resolvedActiveId = storedActiveId;
      } else {
        resolvedActiveId = watchlists.first.id;
      }

      if (resolvedActiveId != storedActiveId) {
        await _repository.saveActiveWatchlistId(resolvedActiveId);
      }

      emit(
        state.copyWith(
          status: WatchlistStatus.loaded,
          watchlists: List<Watchlist>.unmodifiable(watchlists),
          activeWatchlistId: resolvedActiveId,
          clearActiveWatchlistId: resolvedActiveId == null,
          clearErrorMessage: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: WatchlistStatus.failure,
          errorMessage: 'Failed to load watchlists',
        ),
      );
    }
  }

  Future<void> _onSelected(
    WatchlistSelected event,
    Emitter<WatchlistState> emit,
  ) async {
    final bool exists = state.watchlists.any(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (!exists) {
      return;
    }
    await _repository.saveActiveWatchlistId(event.watchlistId);
    emit(
      state.copyWith(
        activeWatchlistId: event.watchlistId,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onCreated(
    WatchlistCreated event,
    Emitter<WatchlistState> emit,
  ) async {
    final String trimmed = event.name.trim();
    if (trimmed.isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'Watchlist name cannot be empty',
        ),
      );
      return;
    }

    final DateTime now = _now();
    final Watchlist created = Watchlist(
      id: _nextId(now),
      name: trimmed,
      symbols: const <String>[],
      createdAt: now,
      updatedAt: now,
    );
    final List<Watchlist> nextWatchlists = List<Watchlist>.unmodifiable(
      <Watchlist>[...state.watchlists, created],
    );

    await _repository.saveWatchlists(nextWatchlists);
    await _repository.saveActiveWatchlistId(created.id);

    emit(
      state.copyWith(
        status: WatchlistStatus.loaded,
        watchlists: nextWatchlists,
        activeWatchlistId: created.id,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onRenamed(
    WatchlistRenamed event,
    Emitter<WatchlistState> emit,
  ) async {
    final String trimmed = event.newName.trim();
    if (trimmed.isEmpty) {
      emit(
        state.copyWith(
          errorMessage: 'Watchlist name cannot be empty',
        ),
      );
      return;
    }

    final int index = state.watchlists.indexWhere(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (index == -1) {
      return;
    }

    final Watchlist current = state.watchlists[index];
    if (current.name == trimmed) {
      if (state.errorMessage != null) {
        emit(state.copyWith(clearErrorMessage: true));
      }
      return;
    }

    final List<Watchlist> nextWatchlists = List<Watchlist>.of(state.watchlists);
    nextWatchlists[index] = current.copyWith(
      name: trimmed,
      updatedAt: _now(),
    );

    final List<Watchlist> unmodifiable =
        List<Watchlist>.unmodifiable(nextWatchlists);
    await _repository.saveWatchlists(unmodifiable);

    emit(
      state.copyWith(
        watchlists: unmodifiable,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onDeleted(
    WatchlistDeleted event,
    Emitter<WatchlistState> emit,
  ) async {
    final int removedIndex = state.watchlists.indexWhere(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (removedIndex == -1) {
      return;
    }

    final List<Watchlist> nextWatchlists = List<Watchlist>.of(state.watchlists)
      ..removeAt(removedIndex);

    final String? nextActiveId;
    if (nextWatchlists.isEmpty) {
      nextActiveId = null;
    } else if (state.activeWatchlistId == event.watchlistId ||
        state.activeWatchlist?.id == event.watchlistId) {
      final int fallbackIndex = removedIndex < nextWatchlists.length
          ? removedIndex
          : nextWatchlists.length - 1;
      nextActiveId = nextWatchlists[fallbackIndex].id;
    } else if (state.activeWatchlistId != null &&
        nextWatchlists.any((Watchlist w) => w.id == state.activeWatchlistId)) {
      nextActiveId = state.activeWatchlistId;
    } else {
      nextActiveId = nextWatchlists.first.id;
    }

    final List<Watchlist> unmodifiable =
        List<Watchlist>.unmodifiable(nextWatchlists);
    await _repository.saveWatchlists(unmodifiable);
    await _repository.saveActiveWatchlistId(nextActiveId);

    emit(
      state.copyWith(
        watchlists: unmodifiable,
        activeWatchlistId: nextActiveId,
        clearActiveWatchlistId: nextActiveId == null,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onStockAdded(
    WatchlistStockAdded event,
    Emitter<WatchlistState> emit,
  ) async {
    if (!kMarketStockBySymbol.containsKey(event.symbol)) {
      emit(
        state.copyWith(
          errorMessage: 'Unknown stock symbol: ${event.symbol}',
        ),
      );
      return;
    }

    final int index = state.watchlists.indexWhere(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (index == -1) {
      return;
    }

    final Watchlist current = state.watchlists[index];
    if (current.symbols.contains(event.symbol)) {
      if (state.errorMessage != null) {
        emit(state.copyWith(clearErrorMessage: true));
      }
      return;
    }

    final List<Watchlist> nextWatchlists = List<Watchlist>.of(state.watchlists);
    nextWatchlists[index] = current.copyWith(
      symbols: List<String>.unmodifiable(<String>[
        ...current.symbols,
        event.symbol,
      ]),
      updatedAt: _now(),
    );

    final List<Watchlist> unmodifiable =
        List<Watchlist>.unmodifiable(nextWatchlists);
    await _repository.saveWatchlists(unmodifiable);

    emit(
      state.copyWith(
        watchlists: unmodifiable,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onStockRemoved(
    WatchlistStockRemoved event,
    Emitter<WatchlistState> emit,
  ) async {
    final int index = state.watchlists.indexWhere(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (index == -1) {
      return;
    }

    final Watchlist current = state.watchlists[index];
    if (!current.symbols.contains(event.symbol)) {
      return;
    }

    final List<String> nextSymbols = current.symbols
        .where((String symbol) => symbol != event.symbol)
        .toList(growable: false);
    final List<Watchlist> nextWatchlists = List<Watchlist>.of(state.watchlists);
    nextWatchlists[index] = current.copyWith(
      symbols: List<String>.unmodifiable(nextSymbols),
      updatedAt: _now(),
    );

    final List<Watchlist> unmodifiable =
        List<Watchlist>.unmodifiable(nextWatchlists);
    await _repository.saveWatchlists(unmodifiable);

    emit(
      state.copyWith(
        watchlists: unmodifiable,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onStocksReordered(
    WatchlistStocksReordered event,
    Emitter<WatchlistState> emit,
  ) async {
    final int index = state.watchlists.indexWhere(
      (Watchlist w) => w.id == event.watchlistId,
    );
    if (index == -1) {
      return;
    }

    final Watchlist current = state.watchlists[index];
    final int length = current.symbols.length;
    if (length <= 1 || event.oldIndex < 0 || event.oldIndex >= length) {
      return;
    }

    int targetIndex = event.newIndex;
    if (targetIndex > event.oldIndex) {
      targetIndex -= 1;
    }
    targetIndex = targetIndex.clamp(0, length - 1);

    if (targetIndex == event.oldIndex) {
      return;
    }

    final List<String> nextSymbols = List<String>.of(current.symbols);
    final String moved = nextSymbols.removeAt(event.oldIndex);
    nextSymbols.insert(targetIndex, moved);

    final List<Watchlist> nextWatchlists = List<Watchlist>.of(state.watchlists);
    nextWatchlists[index] = current.copyWith(
      symbols: List<String>.unmodifiable(nextSymbols),
      updatedAt: _now(),
    );

    final List<Watchlist> unmodifiable =
        List<Watchlist>.unmodifiable(nextWatchlists);
    await _repository.saveWatchlists(unmodifiable);

    emit(
      state.copyWith(
        watchlists: unmodifiable,
        clearErrorMessage: true,
      ),
    );
  }

  String _nextId(DateTime now) {
    final String Function()? generator = _idGenerator;
    if (generator != null) {
      return generator();
    }
    _idCounter += 1;
    return 'wl_${now.microsecondsSinceEpoch}_$_idCounter';
  }
}
