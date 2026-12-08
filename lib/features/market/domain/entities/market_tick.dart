import 'package:equatable/equatable.dart';

enum PriceDirection {
  up,
  down,
  unchanged,
}

class MarketTick extends Equatable {
  const MarketTick({
    required this.symbol,
    required this.ltpPaise,
    required this.previousClosePaise,
    required this.direction,
    required this.timestamp,
  });

  final String symbol;
  final int ltpPaise;
  final int previousClosePaise;
  final PriceDirection direction;
  final DateTime timestamp;

  @override
  List<Object?> get props => <Object?>[
        symbol,
        ltpPaise,
        previousClosePaise,
        direction,
        timestamp,
      ];
}
