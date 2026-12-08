import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/features/holdings/holdings_di.dart';
import 'package:trading_app/features/market/market_di.dart';
import 'package:trading_app/features/trade_ticket/trade_ticket_di.dart';
import 'package:trading_app/features/watchlist/watchlist_di.dart';

final GetIt sl = GetIt.instance;

Future<void> configureDependencies({
  KeyValueStore? keyValueStore,
  GetIt? getIt,
}) async {
  final GetIt target = getIt ?? sl;
  await target.reset();

  if (!target.isRegistered<KeyValueStore>()) {
    final KeyValueStore resolvedStore = keyValueStore ??
        SharedPreferencesKeyValueStore(
          await SharedPreferences.getInstance(),
        );
    target.registerSingleton<KeyValueStore>(resolvedStore);
  }

  if (!target.isRegistered<PortfolioPersistenceStore>()) {
    target.registerLazySingleton<PortfolioPersistenceStore>(
      () => PortfolioPersistenceStore(target<KeyValueStore>()),
      dispose: (PortfolioPersistenceStore store) => store.dispose(),
    );
  }

  registerMarketDependencies(target);
  registerWatchlistDependencies(target);
  registerHoldingsDependencies(target);
  registerTradeTicketDependencies(target);
}
