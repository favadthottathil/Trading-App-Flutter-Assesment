import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';

abstract interface class WalletRepository {
  Future<Wallet> loadWallet();

  Stream<Wallet> watchWallet();
}
