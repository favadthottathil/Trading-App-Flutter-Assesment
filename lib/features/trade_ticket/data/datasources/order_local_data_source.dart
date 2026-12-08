import 'package:collection/collection.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';

class OrderLocalDataSource {
  OrderLocalDataSource(this._store);

  static const ListEquality<PersistedOrder> _listEquality =
      ListEquality<PersistedOrder>();

  final PortfolioPersistenceStore _store;

  Future<List<PersistedOrder>> loadOrders() async {
    final PortfolioSnapshot snapshot = await _store.load();
    return _sortNewestFirst(snapshot.orders);
  }

  Stream<List<PersistedOrder>> watchOrders() {
    return _store
        .watchSnapshot()
        .map((PortfolioSnapshot snapshot) => _sortNewestFirst(snapshot.orders))
        .distinct(_listEquality.equals);
  }

  static List<PersistedOrder> _sortNewestFirst(List<PersistedOrder> orders) {
    if (orders.length <= 1) {
      return List<PersistedOrder>.unmodifiable(orders);
    }
    final List<PersistedOrder> copy = List<PersistedOrder>.of(orders);
    mergeSort<PersistedOrder>(
      copy,
      compare: (PersistedOrder a, PersistedOrder b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return List<PersistedOrder>.unmodifiable(copy);
  }
}
