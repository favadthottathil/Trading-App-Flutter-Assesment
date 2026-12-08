import 'package:equatable/equatable.dart';

sealed class WatchlistEvent extends Equatable {
  const WatchlistEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

final class WatchlistLoadRequested extends WatchlistEvent {
  const WatchlistLoadRequested();
}

final class WatchlistSelected extends WatchlistEvent {
  const WatchlistSelected(this.watchlistId);

  final String watchlistId;

  @override
  List<Object?> get props => <Object?>[watchlistId];
}

final class WatchlistCreated extends WatchlistEvent {
  const WatchlistCreated(this.name);

  final String name;

  @override
  List<Object?> get props => <Object?>[name];
}

final class WatchlistRenamed extends WatchlistEvent {
  const WatchlistRenamed({
    required this.watchlistId,
    required this.newName,
  });

  final String watchlistId;
  final String newName;

  @override
  List<Object?> get props => <Object?>[watchlistId, newName];
}

final class WatchlistDeleted extends WatchlistEvent {
  const WatchlistDeleted(this.watchlistId);

  final String watchlistId;

  @override
  List<Object?> get props => <Object?>[watchlistId];
}

final class WatchlistStockAdded extends WatchlistEvent {
  const WatchlistStockAdded({
    required this.watchlistId,
    required this.symbol,
  });

  final String watchlistId;
  final String symbol;

  @override
  List<Object?> get props => <Object?>[watchlistId, symbol];
}

final class WatchlistStockRemoved extends WatchlistEvent {
  const WatchlistStockRemoved({
    required this.watchlistId,
    required this.symbol,
  });

  final String watchlistId;
  final String symbol;

  @override
  List<Object?> get props => <Object?>[watchlistId, symbol];
}

final class WatchlistStocksReordered extends WatchlistEvent {
  const WatchlistStocksReordered({
    required this.watchlistId,
    required this.oldIndex,
    required this.newIndex,
  });

  final String watchlistId;
  final int oldIndex;
  final int newIndex;

  @override
  List<Object?> get props => <Object?>[watchlistId, oldIndex, newIndex];
}
