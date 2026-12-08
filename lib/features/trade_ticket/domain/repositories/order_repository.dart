import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';

abstract interface class OrderRepository {
  Future<List<Order>> loadOrders();

  Stream<List<Order>> watchOrders();
}
