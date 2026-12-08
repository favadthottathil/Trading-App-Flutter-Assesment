import 'package:equatable/equatable.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/utils/decimal_math.dart';

class Holding extends Equatable {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.totalCostPaise,
  });

  factory Holding.fromPersisted(PersistedHolding persisted) {
    return Holding(
      symbol: persisted.symbol,
      quantity: persisted.quantity,
      totalCostPaise: persisted.totalCostPaise,
    );
  }

  final String symbol;
  final int quantity;
  final int totalCostPaise;

  int get avgCostPaise => DecimalMath.calculateAvgCostPaise(
        totalCostPaise: totalCostPaise,
        quantity: quantity,
      );

  PersistedHolding toPersisted() {
    return PersistedHolding(
      symbol: symbol,
      quantity: quantity,
      totalCostPaise: totalCostPaise,
    );
  }

  Holding copyWith({
    String? symbol,
    int? quantity,
    int? totalCostPaise,
  }) {
    return Holding(
      symbol: symbol ?? this.symbol,
      quantity: quantity ?? this.quantity,
      totalCostPaise: totalCostPaise ?? this.totalCostPaise,
    );
  }

  @override
  List<Object?> get props => <Object?>[symbol, quantity, totalCostPaise];
}
