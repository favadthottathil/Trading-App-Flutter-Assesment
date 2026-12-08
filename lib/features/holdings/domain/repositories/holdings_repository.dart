import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';

abstract interface class HoldingsRepository {
  Future<List<Holding>> loadHoldings();

  Stream<List<Holding>> watchHoldings();

  Future<void> upsertHolding(Holding holding);

  Future<void> removeHolding(String symbol);

  static List<PersistedHolding> applyBuyToPersistedList(
    List<PersistedHolding> current, {
    required String symbol,
    required int quantity,
    required int totalCostPaise,
  }) {
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Buy quantity must be positive',
      );
    }
    if (totalCostPaise < 0) {
      throw ArgumentError.value(
        totalCostPaise,
        'totalCostPaise',
        'Total cost must be non-negative',
      );
    }

    final List<PersistedHolding> next = <PersistedHolding>[];
    bool updated = false;

    for (final PersistedHolding existing in current) {
      if (existing.symbol == symbol) {
        next.add(
          PersistedHolding(
            symbol: symbol,
            quantity: existing.quantity + quantity,
            totalCostPaise: existing.totalCostPaise + totalCostPaise,
          ),
        );
        updated = true;
      } else {
        next.add(existing);
      }
    }

    if (!updated) {
      next.add(
        PersistedHolding(
          symbol: symbol,
          quantity: quantity,
          totalCostPaise: totalCostPaise,
        ),
      );
    }

    return List<PersistedHolding>.unmodifiable(next);
  }

  static List<PersistedHolding> applySellToPersistedList(
    List<PersistedHolding> current, {
    required String symbol,
    required int sellQuantity,
  }) {
    if (sellQuantity <= 0) {
      throw ArgumentError.value(
        sellQuantity,
        'sellQuantity',
        'Sell quantity must be positive',
      );
    }

    PersistedHolding? target;
    for (final PersistedHolding holding in current) {
      if (holding.symbol == symbol) {
        target = holding;
        break;
      }
    }

    if (target == null) {
      throw StateError('No holding found for symbol $symbol');
    }
    if (sellQuantity > target.quantity) {
      throw StateError(
        'Insufficient quantity for $symbol: owned ${target.quantity}, requested $sellQuantity',
      );
    }

    final List<PersistedHolding> next = <PersistedHolding>[];
    for (final PersistedHolding existing in current) {
      if (existing.symbol != symbol) {
        next.add(existing);
        continue;
      }

      final int remainingQty = existing.quantity - sellQuantity;
      if (remainingQty <= 0) {
        continue;
      }

      final int soldCostPaise = DecimalMath.calculateSoldCostPaise(
        totalCostPaise: existing.totalCostPaise,
        sellQuantity: sellQuantity,
        oldQuantity: existing.quantity,
      );
      final int remainingCostPaise = existing.totalCostPaise - soldCostPaise;

      next.add(
        PersistedHolding(
          symbol: symbol,
          quantity: remainingQty,
          totalCostPaise: remainingCostPaise,
        ),
      );
    }

    return List<PersistedHolding>.unmodifiable(next);
  }
}
