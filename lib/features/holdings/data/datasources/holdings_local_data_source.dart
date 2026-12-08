import 'package:collection/collection.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';

class HoldingsLocalDataSource {
  HoldingsLocalDataSource(this._store);

  static const ListEquality<PersistedHolding> _listEquality =
      ListEquality<PersistedHolding>();

  final PortfolioPersistenceStore _store;

  Future<List<PersistedHolding>> loadHoldings() async {
    final PortfolioSnapshot snapshot = await _store.load();
    return snapshot.holdings;
  }

  Stream<List<PersistedHolding>> watchHoldings() {
    return _store
        .watchSnapshot()
        .map((PortfolioSnapshot snapshot) => snapshot.holdings)
        .distinct(_listEquality.equals);
  }

  Future<void> upsertHolding(PersistedHolding holding) {
    if (holding.quantity <= 0) {
      throw ArgumentError.value(
        holding.quantity,
        'holding.quantity',
        'Holding quantity must be positive',
      );
    }
    if (holding.totalCostPaise < 0) {
      throw ArgumentError.value(
        holding.totalCostPaise,
        'holding.totalCostPaise',
        'Holding totalCostPaise must be non-negative',
      );
    }

    return _store.runTransaction<void>((PortfolioSnapshot current) {
      final List<PersistedHolding> nextHoldings = <PersistedHolding>[];
      bool replaced = false;
      for (final PersistedHolding existing in current.holdings) {
        if (existing.symbol == holding.symbol) {
          nextHoldings.add(holding);
          replaced = true;
        } else {
          nextHoldings.add(existing);
        }
      }
      if (!replaced) {
        nextHoldings.add(holding);
      }

      return (
        next: current.copyWith(
          holdings: List<PersistedHolding>.unmodifiable(nextHoldings),
        ),
        result: null,
      );
    });
  }

  Future<void> removeHolding(String symbol) {
    return _store.runTransaction<void>((PortfolioSnapshot current) {
      final List<PersistedHolding> nextHoldings = current.holdings
          .where((PersistedHolding h) => h.symbol != symbol)
          .toList(growable: false);

      return (
        next: current.copyWith(
          holdings: List<PersistedHolding>.unmodifiable(nextHoldings),
        ),
        result: null,
      );
    });
  }

  static List<PersistedHolding> applyBuy(
    List<PersistedHolding> current, {
    required String symbol,
    required int quantity,
    required int totalCostPaise,
  }) {
    return HoldingsRepository.applyBuyToPersistedList(
      current,
      symbol: symbol,
      quantity: quantity,
      totalCostPaise: totalCostPaise,
    );
  }

  static List<PersistedHolding> applySell(
    List<PersistedHolding> current, {
    required String symbol,
    required int sellQuantity,
  }) {
    return HoldingsRepository.applySellToPersistedList(
      current,
      symbol: symbol,
      sellQuantity: sellQuantity,
    );
  }
}
