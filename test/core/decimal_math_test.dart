import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/utils/decimal_math.dart';

void main() {
  group('DecimalMath.multiplyPriceByQuantity', () {
    test('multiplies price and quantity exactly', () {
      expect(DecimalMath.multiplyPriceByQuantity(294550, 10), 2945500);
      expect(DecimalMath.multiplyPriceByQuantity(48625, 0), 0);
      expect(DecimalMath.multiplyPriceByQuantity(0, 25), 0);
    });

    test('handles large values without precision loss', () {
      expect(
        DecimalMath.multiplyPriceByQuantity(412875, 1000000),
        412875000000,
      );
    });
  });

  group('DecimalMath.calculateChangePaise', () {
    test('computes signed difference accurately', () {
      expect(DecimalMath.calculateChangePaise(300000, 294550), 5450);
      expect(DecimalMath.calculateChangePaise(290000, 294550), -4550);
      expect(DecimalMath.calculateChangePaise(294550, 294550), 0);
    });
  });

  group('DecimalMath.calculatePercentHundredths', () {
    test('returns 0 when denominator is 0', () {
      expect(DecimalMath.calculatePercentHundredths(500, 0), 0);
      expect(DecimalMath.calculatePercentHundredths(-500, 0), 0);
      expect(DecimalMath.calculatePercentHundredths(0, 0), 0);
    });

    test('computes exact basis-point percentages', () {
      expect(DecimalMath.calculatePercentHundredths(125, 10000), 125);
      expect(DecimalMath.calculatePercentHundredths(-50, 10000), -50);
      expect(DecimalMath.calculatePercentHundredths(0, 10000), 0);
      expect(DecimalMath.calculatePercentHundredths(10000, 10000), 10000);
    });

    test('rounds half-up away from zero on exact .5 ties', () {
      // 1 / 20000 = 0.005% -> 0.5 hundredths -> +1 (+0.01%)
      expect(DecimalMath.calculatePercentHundredths(1, 20000), 1);
      // -1 / 20000 = -0.005% -> -0.5 hundredths -> -1 (-0.01%)
      expect(DecimalMath.calculatePercentHundredths(-1, 20000), -1);
      // 3 / 20000 = 0.015% -> 1.5 hundredths -> +2 (+0.02%)
      expect(DecimalMath.calculatePercentHundredths(3, 20000), 2);
      // -3 / 20000 = -0.015% -> -1.5 hundredths -> -2 (-0.02%)
      expect(DecimalMath.calculatePercentHundredths(-3, 20000), -2);
    });

    test('does not round up just below half', () {
      expect(DecimalMath.calculatePercentHundredths(1, 20001), 0);
      expect(DecimalMath.calculatePercentHundredths(-1, 20001), 0);
    });

    test('handles negative denominators cleanly', () {
      expect(DecimalMath.calculatePercentHundredths(100, -10000), -100);
      expect(DecimalMath.calculatePercentHundredths(-100, -10000), 100);
    });
  });

  group('DecimalMath.calculateAvgCostPaise', () {
    test('returns 0 when quantity is zero or negative', () {
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 1000, quantity: 0),
        0,
      );
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 1000, quantity: -2),
        0,
      );
    });

    test('computes average cost with half-up rounding', () {
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 1000, quantity: 4),
        250,
      );
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 101, quantity: 2),
        51,
      );
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 100, quantity: 3),
        33,
      );
      expect(
        DecimalMath.calculateAvgCostPaise(totalCostPaise: 101, quantity: 3),
        34,
      );
    });
  });

  group('DecimalMath.calculateSoldCostPaise', () {
    test('returns 0 for non-positive quantities', () {
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1000,
          sellQuantity: 0,
          oldQuantity: 5,
        ),
        0,
      );
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1000,
          sellQuantity: -1,
          oldQuantity: 5,
        ),
        0,
      );
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1000,
          sellQuantity: 2,
          oldQuantity: 0,
        ),
        0,
      );
    });

    test('returns full cost when selling entire holding', () {
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 12345,
          sellQuantity: 5,
          oldQuantity: 5,
        ),
        12345,
      );
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 12345,
          sellQuantity: 7,
          oldQuantity: 5,
        ),
        12345,
      );
    });

    test('prorates partial sell cost with half-up rounding', () {
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1001,
          sellQuantity: 1,
          oldQuantity: 2,
        ),
        501,
      );
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1000,
          sellQuantity: 1,
          oldQuantity: 3,
        ),
        333,
      );
      expect(
        DecimalMath.calculateSoldCostPaise(
          totalCostPaise: 1000,
          sellQuantity: 2,
          oldQuantity: 3,
        ),
        667,
      );
    });
  });

  group('DecimalMath.parseQuantity', () {
    test('rejects empty and whitespace-only inputs', () {
      expect(
        DecimalMath.parseQuantity(''),
        const QuantityParseResult.invalid(QuantityValidationError.empty),
      );
      expect(
        DecimalMath.parseQuantity('   \t\n  '),
        const QuantityParseResult.invalid(QuantityValidationError.empty),
      );
    });

    test('rejects fractional, alphabetic, formatted, and overflowing inputs', () {
      for (final String input in <String>[
        '1.5',
        '2.0',
        '0.5',
        'abc',
        '10a',
        '1,000',
        '+5',
        '99999999999999999999999999',
      ]) {
        final QuantityParseResult result = DecimalMath.parseQuantity(input);
        expect(result.isValid, isFalse, reason: 'Expected invalid for "$input"');
        expect(
          result.error,
          QuantityValidationError.nonInteger,
          reason: 'Expected nonInteger for "$input"',
        );
      }
    });

    test('rejects zero and negative integers', () {
      for (final String input in <String>['0', '-0', '-1', '-42']) {
        final QuantityParseResult result = DecimalMath.parseQuantity(input);
        expect(result.isValid, isFalse, reason: 'Expected invalid for "$input"');
        expect(
          result.error,
          QuantityValidationError.zeroOrNegative,
          reason: 'Expected zeroOrNegative for "$input"',
        );
      }
    });

    test('accepts valid positive integers with optional surrounding spaces', () {
      final QuantityParseResult one = DecimalMath.parseQuantity('1');
      expect(one.isValid, isTrue);
      expect(one.quantity, 1);

      final QuantityParseResult trimmed = DecimalMath.parseQuantity('  42  ');
      expect(trimmed.isValid, isTrue);
      expect(trimmed.quantity, 42);

      final QuantityParseResult zeroPadded = DecimalMath.parseQuantity('007');
      expect(zeroPadded.isValid, isTrue);
      expect(zeroPadded.quantity, 7);
    });
  });

  group('DecimalMath.formatRupees', () {
    test('formats Indian digit grouping accurately', () {
      expect(DecimalMath.formatRupees(0), '₹0.00');
      expect(DecimalMath.formatRupees(5), '₹0.05');
      expect(DecimalMath.formatRupees(-5), '-₹0.05');
      expect(DecimalMath.formatRupees(99900), '₹999.00');
      expect(DecimalMath.formatRupees(100000), '₹1,000.00');
      expect(DecimalMath.formatRupees(-123450), '-₹1,234.50');
      expect(DecimalMath.formatRupees(50000000), '₹5,00,000.00');
      expect(DecimalMath.formatRupees(12345678900), '₹12,34,56,789.00');
    });

    test('supports withSymbol and withSign flags', () {
      expect(
        DecimalMath.formatRupees(50000000, withSymbol: false),
        '5,00,000.00',
      );
      expect(
        DecimalMath.formatRupees(123450, withSign: true),
        '+₹1,234.50',
      );
      expect(
        DecimalMath.formatRupees(-123450, withSign: true),
        '-₹1,234.50',
      );
      expect(
        DecimalMath.formatRupees(0, withSign: true),
        '₹0.00',
      );
    });
  });

  group('DecimalMath.formatPercent', () {
    test('formats basis points with sign options', () {
      expect(DecimalMath.formatPercent(125), '+1.25%');
      expect(DecimalMath.formatPercent(-50), '-0.50%');
      expect(DecimalMath.formatPercent(0), '0.00%');
      expect(DecimalMath.formatPercent(5), '+0.05%');
      expect(DecimalMath.formatPercent(-5), '-0.05%');
      expect(DecimalMath.formatPercent(125, withSign: false), '1.25%');
      expect(DecimalMath.formatPercent(-50, withSign: false), '-0.50%');
    });
  });

  group('DecimalMath zero-drift invariant over repeated trades', () {
    test('maintains exact paise conservation across 100+ buy and sell cycles', () {
      int walletPaise = kInitialWalletBalancePaise;
      int sharesHeld = 0;
      int holdingCostPaise = 0;
      int realizedPnlPaise = 0;

      for (int i = 1; i <= 120; i++) {
        // Odd prices in paise that would cause IEEE-754 float drift if divided/multiplied in double
        final int buyPrice = 10003 + (i * 37);
        final int buyQty = (i % 7) + 2;
        final int buyValue = DecimalMath.multiplyPriceByQuantity(buyPrice, buyQty);

        walletPaise -= buyValue;
        sharesHeld += buyQty;
        holdingCostPaise += buyValue;

        // Partial sell every cycle
        final int sellQty = (i % 3) + 1;
        final int sellPrice = 10007 + (i * 41);
        final int sellValue =
            DecimalMath.multiplyPriceByQuantity(sellPrice, sellQty);
        final int soldCost = DecimalMath.calculateSoldCostPaise(
          totalCostPaise: holdingCostPaise,
          sellQuantity: sellQty,
          oldQuantity: sharesHeld,
        );

        walletPaise += sellValue;
        sharesHeld -= sellQty;
        holdingCostPaise -= soldCost;
        realizedPnlPaise += sellValue - soldCost;
      }

      // Close remaining position completely
      const int closePrice = 15555;
      final int closeValue =
          DecimalMath.multiplyPriceByQuantity(closePrice, sharesHeld);
      final int finalSoldCost = DecimalMath.calculateSoldCostPaise(
        totalCostPaise: holdingCostPaise,
        sellQuantity: sharesHeld,
        oldQuantity: sharesHeld,
      );
      walletPaise += closeValue;
      holdingCostPaise -= finalSoldCost;
      realizedPnlPaise += closeValue - finalSoldCost;
      sharesHeld = 0;

      expect(sharesHeld, 0);
      expect(holdingCostPaise, 0);
      expect(
        walletPaise - kInitialWalletBalancePaise,
        realizedPnlPaise,
      );
    });
  });
}
