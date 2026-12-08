import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';

abstract interface class WatchlistRepository {
  Future<List<Watchlist>> loadWatchlists();

  Future<void> saveWatchlists(List<Watchlist> watchlists);

  Future<String?> loadActiveWatchlistId();

  Future<void> saveActiveWatchlistId(String? watchlistId);
}
