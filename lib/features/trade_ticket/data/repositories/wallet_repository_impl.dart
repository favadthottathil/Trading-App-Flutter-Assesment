import 'package:trading_app/features/trade_ticket/data/datasources/wallet_local_data_source.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/wallet_repository.dart';

class WalletRepositoryImpl implements WalletRepository {
  WalletRepositoryImpl({
    required WalletLocalDataSource localDataSource,
  }) : _localDataSource = localDataSource;

  final WalletLocalDataSource _localDataSource;

  @override
  Future<Wallet> loadWallet() async {
    final int balancePaise = await _localDataSource.loadWalletBalancePaise();
    return Wallet(balancePaise: balancePaise);
  }

  @override
  Stream<Wallet> watchWallet() {
    return _localDataSource
        .watchWalletBalancePaise()
        .map((int balancePaise) => Wallet(balancePaise: balancePaise));
  }
}
