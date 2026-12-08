import 'package:equatable/equatable.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';

enum OrderSide {
  buy,
  sell;

  String get storageValue {
    switch (this) {
      case OrderSide.buy:
        return 'buy';
      case OrderSide.sell:
        return 'sell';
    }
  }

  String get label {
    switch (this) {
      case OrderSide.buy:
        return 'BUY';
      case OrderSide.sell:
        return 'SELL';
    }
  }

  static OrderSide fromStorage(String value) {
    switch (value) {
      case 'buy':
        return OrderSide.buy;
      case 'sell':
        return OrderSide.sell;
      default:
        throw FormatException('Invalid order side: $value');
    }
  }
}

class Order extends Equatable {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPricePaise,
    required this.totalValuePaise,
    required this.walletBalanceAfterPaise,
    required this.createdAt,
  });

  factory Order.fromPersisted(PersistedOrder persisted) {
    return Order(
      id: persisted.id,
      symbol: persisted.symbol,
      side: OrderSide.fromStorage(persisted.side),
      quantity: persisted.quantity,
      executionPricePaise: persisted.executionPricePaise,
      totalValuePaise: persisted.totalValuePaise,
      walletBalanceAfterPaise: persisted.walletBalanceAfterPaise,
      createdAt: persisted.createdAt,
    );
  }

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final int executionPricePaise;
  final int totalValuePaise;
  final int walletBalanceAfterPaise;
  final DateTime createdAt;

  PersistedOrder toPersisted() {
    return PersistedOrder(
      id: id,
      symbol: symbol,
      side: side.storageValue,
      quantity: quantity,
      executionPricePaise: executionPricePaise,
      totalValuePaise: totalValuePaise,
      walletBalanceAfterPaise: walletBalanceAfterPaise,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        symbol,
        side,
        quantity,
        executionPricePaise,
        totalValuePaise,
        walletBalanceAfterPaise,
        createdAt,
      ];
}
