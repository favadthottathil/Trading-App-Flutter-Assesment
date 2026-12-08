import 'package:meta/meta.dart';

enum QuantityValidationError {
  empty,
  nonInteger,
  zeroOrNegative,
}

@immutable
class QuantityParseResult {
  const QuantityParseResult({
    this.quantity,
    this.error,
  });

  const QuantityParseResult.valid(int this.quantity) : error = null;

  const QuantityParseResult.invalid(QuantityValidationError this.error)
      : quantity = null;

  final int? quantity;
  final QuantityValidationError? error;

  bool get isValid => quantity != null && error == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuantityParseResult &&
          runtimeType == other.runtimeType &&
          quantity == other.quantity &&
          error == other.error;

  @override
  int get hashCode => Object.hash(quantity, error);

  @override
  String toString() => isValid
      ? 'QuantityParseResult.valid($quantity)'
      : 'QuantityParseResult.invalid($error)';
}

abstract final class DecimalMath {
  static final RegExp _integerPattern = RegExp(r'^-?\d+$');

  static int multiplyPriceByQuantity(int pricePaise, int quantity) {
    return (BigInt.from(pricePaise) * BigInt.from(quantity)).toInt();
  }

  static int calculateChangePaise(int currentPaise, int referencePaise) {
    return currentPaise - referencePaise;
  }

  static int calculatePercentHundredths(int deltaPaise, int denominatorPaise) {
    if (denominatorPaise == 0) {
      return 0;
    }
    final BigInt num = BigInt.from(deltaPaise).abs() * BigInt.from(10000);
    final BigInt den = BigInt.from(denominatorPaise).abs();
    final BigInt absRes = (num * BigInt.two + den) ~/ (den * BigInt.two);
    if (absRes == BigInt.zero) {
      return 0;
    }
    final bool isNegative = (deltaPaise < 0) != (denominatorPaise < 0);
    return isNegative ? (-absRes).toInt() : absRes.toInt();
  }

  static int calculateAvgCostPaise({
    required int totalCostPaise,
    required int quantity,
  }) {
    if (quantity <= 0) {
      return 0;
    }
    final BigInt absCost = BigInt.from(totalCostPaise).abs();
    final BigInt qty = BigInt.from(quantity);
    final BigInt absRes = (absCost * BigInt.two + qty) ~/ (qty * BigInt.two);
    if (absRes == BigInt.zero) {
      return 0;
    }
    return totalCostPaise < 0 ? (-absRes).toInt() : absRes.toInt();
  }

  static int calculateSoldCostPaise({
    required int totalCostPaise,
    required int sellQuantity,
    required int oldQuantity,
  }) {
    if (oldQuantity <= 0 || sellQuantity <= 0) {
      return 0;
    }
    if (sellQuantity >= oldQuantity) {
      return totalCostPaise;
    }
    final BigInt absCost = BigInt.from(totalCostPaise).abs();
    final BigInt sellQty = BigInt.from(sellQuantity);
    final BigInt oldQty = BigInt.from(oldQuantity);
    final BigInt absRes =
        (absCost * sellQty * BigInt.two + oldQty) ~/ (oldQty * BigInt.two);
    if (absRes == BigInt.zero) {
      return 0;
    }
    return totalCostPaise < 0 ? (-absRes).toInt() : absRes.toInt();
  }

  static QuantityParseResult parseQuantity(String input) {
    final String trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const QuantityParseResult.invalid(QuantityValidationError.empty);
    }
    if (!_integerPattern.hasMatch(trimmed)) {
      return const QuantityParseResult.invalid(
        QuantityValidationError.nonInteger,
      );
    }
    final int? parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return const QuantityParseResult.invalid(
        QuantityValidationError.nonInteger,
      );
    }
    if (parsed <= 0) {
      return const QuantityParseResult.invalid(
        QuantityValidationError.zeroOrNegative,
      );
    }
    return QuantityParseResult.valid(parsed);
  }

  static String formatRupees(
    int paise, {
    bool withSymbol = true,
    bool withSign = false,
  }) {
    final BigInt absPaise = BigInt.from(paise).abs();
    final BigInt rupees = absPaise ~/ BigInt.from(100);
    final int remPaise = (absPaise % BigInt.from(100)).toInt();
    final String paiseStr = remPaise.toString().padLeft(2, '0');
    final String rupeesStr = rupees.toString();

    final String groupedRupees;
    if (rupeesStr.length <= 3) {
      groupedRupees = rupeesStr;
    } else {
      final String lastThree = rupeesStr.substring(rupeesStr.length - 3);
      final String prefix = rupeesStr.substring(0, rupeesStr.length - 3);
      final StringBuffer prefixBuf = StringBuffer();
      final int firstGroupLen = prefix.length.isOdd ? 1 : 2;
      prefixBuf.write(prefix.substring(0, firstGroupLen));
      for (int i = firstGroupLen; i < prefix.length; i += 2) {
        prefixBuf.write(',');
        prefixBuf.write(prefix.substring(i, i + 2));
      }
      groupedRupees = '$prefixBuf,$lastThree';
    }

    final String sign;
    if (paise < 0) {
      sign = '-';
    } else if (withSign && paise > 0) {
      sign = '+';
    } else {
      sign = '';
    }

    final String symbol = withSymbol ? '₹' : '';
    return '$sign$symbol$groupedRupees.$paiseStr';
  }

  static String formatPercent(
    int hundredths, {
    bool withSign = true,
  }) {
    final BigInt absVal = BigInt.from(hundredths).abs();
    final BigInt whole = absVal ~/ BigInt.from(100);
    final int frac = (absVal % BigInt.from(100)).toInt();
    final String fracStr = frac.toString().padLeft(2, '0');

    final String sign;
    if (hundredths < 0) {
      sign = '-';
    } else if (withSign && hundredths > 0) {
      sign = '+';
    } else {
      sign = '';
    }

    return '$sign$whole.$fracStr%';
  }
}
