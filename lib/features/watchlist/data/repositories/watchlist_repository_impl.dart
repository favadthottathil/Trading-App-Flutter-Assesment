import 'package:trading_app/features/watchlist/data/datasources/watchlist_local_data_source.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';
import 'package:trading_app/features/watchlist/domain/repositories/watchlist_repository.dart';

class WatchlistRepositoryImpl implements WatchlistRepository {
  WatchlistRepositoryImpl(this._localDataSource);

  final WatchlistLocalDataSource _localDataSource;

  @override
  Future<List<Watchlist>> loadWatchlists() =>
      _localDataSource.loadWatchlists();

  @override
  Future<void> saveWatchlists(List<Watchlist> watchlists) =>
      _localDataSource.saveWatchlists(watchlists);

  @override
  Future<String?> loadActiveWatchlistId() =>
      _localDataSource.loadActiveWatchlistId();

  @override
  Future<void> saveActiveWatchlistId(String? watchlistId) =>
      _localDataSource.saveActiveWatchlistId(watchlistId);
}
