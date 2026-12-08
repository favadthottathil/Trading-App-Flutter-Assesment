import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/trade_ticket/data/datasources/order_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/order_repository.dart';

class OrderRepositoryImpl implements OrderRepository {
  OrderRepositoryImpl({
    required OrderLocalDataSource localDataSource,
  }) : _localDataSource = localDataSource;

  final OrderLocalDataSource _localDataSource;

  @override
  Future<List<Order>> loadOrders() async {
    final List<PersistedOrder> persisted = await _localDataSource.loadOrders();
    return List<Order>.unmodifiable(
      persisted.map(Order.fromPersisted),
    );
  }

  @override
  Stream<List<Order>> watchOrders() {
    return _localDataSource.watchOrders().map(
          (List<PersistedOrder> persisted) => List<Order>.unmodifiable(
            persisted.map(Order.fromPersisted),
          ),
        );
  }
}
