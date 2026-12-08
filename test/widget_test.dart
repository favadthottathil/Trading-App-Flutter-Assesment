import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/di/service_locator.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/features/holdings/presentation/screens/holdings_screen.dart';
import 'package:trading_app/features/market/presentation/screens/market_screen.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/trade_ticket_screen.dart';
import 'package:trading_app/features/watchlist/presentation/screens/watchlist_screen.dart';

void main() {
  testWidgets(
    'TradingApp boots over InMemoryKeyValueStore and switches all 4 tabs cleanly',
    (WidgetTester tester) async {
      final GetIt locator = GetIt.asNewInstance();
      addTearDown(() async {
        await locator.reset();
      });

      await configureDependencies(
        keyValueStore: InMemoryKeyValueStore(),
        getIt: locator,
      );

      await tester.pumpWidget(
        TradingApp(
          getIt: locator,
          autoStartMarketFeed: false,
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 4 NavigationBar destinations render.
      expect(
        find.byKey(const ValueKey<String>('nav_tab_market')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('nav_tab_watchlist')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('nav_tab_trade')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('nav_tab_holdings')),
        findsOneWidget,
      );

      // Initial tab: Market.
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(find.text('Markets'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('market_row_RELIANCE')),
        findsOneWidget,
      );

      // Switch to Watchlist tab.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_watchlist')));
      await tester.pumpAndSettle();
      expect(find.byType(WatchlistScreen), findsOneWidget);
      expect(find.byType(MarketScreen), findsNothing);
      expect(find.text('Watchlists'), findsOneWidget);

      // Switch to Trade tab.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_trade')));
      await tester.pumpAndSettle();
      expect(find.byType(TradeTicketScreen), findsOneWidget);
      expect(find.byType(WatchlistScreen), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('trade_submit_button')),
        findsOneWidget,
      );

      // Switch to Holdings tab.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_holdings')));
      await tester.pumpAndSettle();
      expect(find.byType(HoldingsScreen), findsOneWidget);
      expect(find.byType(TradeTicketScreen), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('holdings_empty_state')),
        findsOneWidget,
      );

      // Switch back to Market tab and tap INFY to push pre-filled TradeTicketScreen.
      await tester.tap(find.byKey(const ValueKey<String>('nav_tab_market')));
      await tester.pumpAndSettle();
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(find.byType(HoldingsScreen), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('market_row_INFY')));
      await tester.pumpAndSettle();
      expect(find.byType(TradeTicketScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('trade_back_button')),
        findsOneWidget,
      );
      expect(find.text('Held (INFY)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('trade_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
