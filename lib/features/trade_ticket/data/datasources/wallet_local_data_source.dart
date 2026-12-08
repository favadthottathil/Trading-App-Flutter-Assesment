import 'package:trading_app/core/storage/portfolio_persistence_store.dart';

class WalletLocalDataSource {
  WalletLocalDataSource(this._store);

  final PortfolioPersistenceStore _store;

  Future<int> loadWalletBalancePaise() async {
    final PortfolioSnapshot snapshot = await _store.load();
    return snapshot.walletBalancePaise;
  }

  Stream<int> watchWalletBalancePaise() {
    return _store
        .watchSnapshot()
        .map((PortfolioSnapshot snapshot) => snapshot.walletBalancePaise)
        .distinct();
  }
}
