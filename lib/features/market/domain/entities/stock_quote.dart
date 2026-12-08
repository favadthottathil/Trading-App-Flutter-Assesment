import 'package:equatable/equatable.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';

class StockQuote extends Equatable {
  const StockQuote({
    required this.symbol,
    required this.companyName,
    required this.ltpPaise,
    required this.previousClosePaise,
    required this.lastTickDirection,
    required this.tickSequence,
    required this.updatedAt,
  });

  final String symbol;
  final String companyName;
  final int ltpPaise;
  final int previousClosePaise;
  final PriceDirection lastTickDirection;
  final int tickSequence;
  final DateTime updatedAt;

  int get changePaise =>
      DecimalMath.calculateChangePaise(ltpPaise, previousClosePaise);

  int get changePercentHundredths => DecimalMath.calculatePercentHundredths(
        changePaise,
        previousClosePaise,
      );

  StockQuote copyWith({
    String? symbol,
    String? companyName,
    int? ltpPaise,
    int? previousClosePaise,
    PriceDirection? lastTickDirection,
    int? tickSequence,
    DateTime? updatedAt,
  }) {
    return StockQuote(
      symbol: symbol ?? this.symbol,
      companyName: companyName ?? this.companyName,
      ltpPaise: ltpPaise ?? this.ltpPaise,
      previousClosePaise: previousClosePaise ?? this.previousClosePaise,
      lastTickDirection: lastTickDirection ?? this.lastTickDirection,
      tickSequence: tickSequence ?? this.tickSequence,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        symbol,
        companyName,
        ltpPaise,
        previousClosePaise,
        lastTickDirection,
        tickSequence,
        updatedAt,
      ];
}
