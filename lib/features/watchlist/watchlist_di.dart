import 'package:get_it/get_it.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/features/watchlist/data/datasources/watchlist_local_data_source.dart';
import 'package:trading_app/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:trading_app/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';

void registerWatchlistDependencies(GetIt sl) {
  if (!sl.isRegistered<WatchlistLocalDataSource>()) {
    sl.registerLazySingleton<WatchlistLocalDataSource>(
      () => WatchlistLocalDataSource(sl<KeyValueStore>()),
    );
  }

  if (!sl.isRegistered<WatchlistRepository>()) {
    sl.registerLazySingleton<WatchlistRepository>(
      () => WatchlistRepositoryImpl(sl<WatchlistLocalDataSource>()),
    );
  }

  if (!sl.isRegistered<WatchlistBloc>()) {
    sl.registerFactory<WatchlistBloc>(
      () => WatchlistBloc(repository: sl<WatchlistRepository>()),
    );
  }
}
