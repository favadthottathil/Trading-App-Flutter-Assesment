import 'package:get_it/get_it.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';

void registerMarketDependencies(GetIt sl) {
  if (!sl.isRegistered<MockMarketDataFeed>()) {
    sl.registerLazySingleton<MockMarketDataFeed>(
      () => MockMarketDataFeed(),
      dispose: (MockMarketDataFeed feed) => feed.dispose(),
    );
  }

  if (!sl.isRegistered<MarketRepository>()) {
    sl.registerLazySingleton<MarketRepository>(
      () => MarketRepositoryImpl(feed: sl<MockMarketDataFeed>()),
      dispose: (MarketRepository repository) => repository.dispose(),
    );
  }

  if (!sl.isRegistered<MarketBloc>()) {
    sl.registerFactory<MarketBloc>(
      () => MarketBloc(repository: sl<MarketRepository>()),
    );
  }
}
