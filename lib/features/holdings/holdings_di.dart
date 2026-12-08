import 'package:get_it/get_it.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/data/repositories/holdings_repository_impl.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';

void registerHoldingsDependencies(GetIt sl) {
  if (!sl.isRegistered<HoldingsLocalDataSource>()) {
    sl.registerLazySingleton<HoldingsLocalDataSource>(
      () => HoldingsLocalDataSource(sl<PortfolioPersistenceStore>()),
    );
  }

  if (!sl.isRegistered<HoldingsRepository>()) {
    sl.registerLazySingleton<HoldingsRepository>(
      () => HoldingsRepositoryImpl(
        localDataSource: sl<HoldingsLocalDataSource>(),
      ),
    );
  }

  if (!sl.isRegistered<HoldingsBloc>()) {
    sl.registerFactory<HoldingsBloc>(
      () => HoldingsBloc(
        holdingsRepository: sl<HoldingsRepository>(),
        marketRepository: sl<MarketRepository>(),
      ),
    );
  }
}
