import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/data/datasources/holdings_local_data_source.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';

class HoldingsRepositoryImpl implements HoldingsRepository {
  HoldingsRepositoryImpl({
    required HoldingsLocalDataSource localDataSource,
  }) : _localDataSource = localDataSource;

  final HoldingsLocalDataSource _localDataSource;

  @override
  Future<List<Holding>> loadHoldings() async {
    final List<PersistedHolding> persisted =
        await _localDataSource.loadHoldings();
    return List<Holding>.unmodifiable(
      persisted.map(Holding.fromPersisted),
    );
  }

  @override
  Stream<List<Holding>> watchHoldings() {
    return _localDataSource.watchHoldings().map(
          (List<PersistedHolding> persisted) => List<Holding>.unmodifiable(
            persisted.map(Holding.fromPersisted),
          ),
        );
  }

  @override
  Future<void> upsertHolding(Holding holding) {
    return _localDataSource.upsertHolding(holding.toPersisted());
  }

  @override
  Future<void> removeHolding(String symbol) {
    return _localDataSource.removeHolding(symbol);
  }
}
