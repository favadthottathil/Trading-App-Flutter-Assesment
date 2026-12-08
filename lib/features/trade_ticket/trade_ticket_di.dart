import 'package:get_it/get_it.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/order_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/wallet_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/order_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/data/repositories/wallet_repository_impl.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/order_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/wallet_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_bloc.dart';

void registerTradeTicketDependencies(GetIt sl) {
  if (!sl.isRegistered<WalletLocalDataSource>()) {
    sl.registerLazySingleton<WalletLocalDataSource>(
      () => WalletLocalDataSource(sl<PortfolioPersistenceStore>()),
    );
  }

  if (!sl.isRegistered<OrderLocalDataSource>()) {
    sl.registerLazySingleton<OrderLocalDataSource>(
      () => OrderLocalDataSource(sl<PortfolioPersistenceStore>()),
    );
  }

  if (!sl.isRegistered<WalletRepository>()) {
    sl.registerLazySingleton<WalletRepository>(
      () => WalletRepositoryImpl(
        localDataSource: sl<WalletLocalDataSource>(),
      ),
    );
  }

  if (!sl.isRegistered<OrderRepository>()) {
    sl.registerLazySingleton<OrderRepository>(
      () => OrderRepositoryImpl(
        localDataSource: sl<OrderLocalDataSource>(),
      ),
    );
  }

  if (!sl.isRegistered<ExecuteTradeOrderUseCase>()) {
    sl.registerLazySingleton<ExecuteTradeOrderUseCase>(
      () => ExecuteTradeOrderUseCase(
        portfolioStore: sl<PortfolioPersistenceStore>(),
        marketRepository: sl<MarketRepository>(),
      ),
    );
  }

  if (!sl.isRegistered<TradeTicketBloc>()) {
    sl.registerFactory<TradeTicketBloc>(
      () => TradeTicketBloc(
        executeTradeOrder: sl<ExecuteTradeOrderUseCase>(),
        walletRepository: sl<WalletRepository>(),
        holdingsRepository: sl<HoldingsRepository>(),
        orderRepository: sl<OrderRepository>(),
        marketRepository: sl<MarketRepository>(),
      ),
    );
  }
}
