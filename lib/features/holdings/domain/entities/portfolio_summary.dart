import 'package:equatable/equatable.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding_valuation.dart';

class PortfolioSummary extends Equatable {
  const PortfolioSummary({
    required this.totalInvestedPaise,
    required this.totalCurrentValuePaise,
    required this.totalPnlPaise,
    required this.totalPnlPercentHundredths,
  });

  const PortfolioSummary.empty()
      : totalInvestedPaise = 0,
        totalCurrentValuePaise = 0,
        totalPnlPaise = 0,
        totalPnlPercentHundredths = 0;

  factory PortfolioSummary.fromValuations(List<HoldingValuation> valuations) {
    if (valuations.isEmpty) {
      return const PortfolioSummary.empty();
    }

    BigInt investedSum = BigInt.zero;
    BigInt currentValueSum = BigInt.zero;
    for (final HoldingValuation valuation in valuations) {
      investedSum += BigInt.from(valuation.investedPaise);
      currentValueSum += BigInt.from(valuation.currentValuePaise);
    }

    final int totalInvestedPaise = investedSum.toInt();
    final int totalCurrentValuePaise = currentValueSum.toInt();
    final int totalPnlPaise = (currentValueSum - investedSum).toInt();
    final int totalPnlPercentHundredths = DecimalMath.calculatePercentHundredths(
      totalPnlPaise,
      totalInvestedPaise,
    );

    return PortfolioSummary(
      totalInvestedPaise: totalInvestedPaise,
      totalCurrentValuePaise: totalCurrentValuePaise,
      totalPnlPaise: totalPnlPaise,
      totalPnlPercentHundredths: totalPnlPercentHundredths,
    );
  }

  final int totalInvestedPaise;
  final int totalCurrentValuePaise;
  final int totalPnlPaise;
  final int totalPnlPercentHundredths;

  @override
  List<Object?> get props => <Object?>[
        totalInvestedPaise,
        totalCurrentValuePaise,
        totalPnlPaise,
        totalPnlPercentHundredths,
      ];
}
