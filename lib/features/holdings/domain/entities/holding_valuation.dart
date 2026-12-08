import 'package:equatable/equatable.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';

class HoldingValuation extends Equatable {
  const HoldingValuation({
    required this.holding,
    required this.companyName,
    required this.ltpPaise,
    required this.currentValuePaise,
    required this.investedPaise,
    required this.pnlPaise,
    required this.pnlPercentHundredths,
  });

  factory HoldingValuation.fromHoldingAndPrice({
    required Holding holding,
    required String companyName,
    required int ltpPaise,
  }) {
    final int investedPaise = holding.totalCostPaise;
    final int currentValuePaise = DecimalMath.multiplyPriceByQuantity(
      ltpPaise,
      holding.quantity,
    );
    final int pnlPaise = currentValuePaise - investedPaise;
    final int pnlPercentHundredths = DecimalMath.calculatePercentHundredths(
      pnlPaise,
      investedPaise,
    );

    return HoldingValuation(
      holding: holding,
      companyName: companyName,
      ltpPaise: ltpPaise,
      currentValuePaise: currentValuePaise,
      investedPaise: investedPaise,
      pnlPaise: pnlPaise,
      pnlPercentHundredths: pnlPercentHundredths,
    );
  }

  final Holding holding;
  final String companyName;
  final int ltpPaise;
  final int currentValuePaise;
  final int investedPaise;
  final int pnlPaise;
  final int pnlPercentHundredths;

  String get symbol => holding.symbol;

  int get quantity => holding.quantity;

  int get avgCostPaise => holding.avgCostPaise;

  @override
  List<Object?> get props => <Object?>[
        holding,
        companyName,
        ltpPaise,
        currentValuePaise,
        investedPaise,
        pnlPaise,
        pnlPercentHundredths,
      ];
}
