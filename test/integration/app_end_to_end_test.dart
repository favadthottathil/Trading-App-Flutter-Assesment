import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/di/service_locator.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/holdings/presentation/screens/holdings_screen.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/presentation/screens/market_screen.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/order_confirmation_screen.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/trade_ticket_screen.dart';
import 'package:trading_app/features/watchlist/presentation/screens/watchlist_screen.dart';

int _parseRupeesTextToPaise(String text) {
  final String trimmed = text.trim();
  final bool isNegative = trimmed.startsWith('-');
  final String cleaned = trimmed
      .replaceAll('+', '')
      .replaceAll('-', '')
      .replaceAll('₹', '')
      .replaceAll(',', '');
  final List<String> parts = cleaned.split('.');
  final int rupees = int.parse(parts[0]);
  final int paise = int.parse(parts[1]);
  final int absPaise = (rupees * 100) + paise;
  return isNegative ? -absPaise : absPaise;
}

Future<void> _switchTab(
  WidgetTester tester,
  String label, {
  bool settle = true,
}) async {
  final Finder tabFinder = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
  expect(tabFinder, findsOneWidget);
  await tester.tap(tabFinder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('TradingApp end-to-end black-box tests', () {
    testWidgets(
      '1. End-to-end trading flow, live holdings valuation, sell-to-empty, and navigation price freshness',
      (WidgetTester tester) async {
        final GetIt sl = GetIt.asNewInstance();
        final InMemoryKeyValueStore store = InMemoryKeyValueStore();
        await configureDependencies(keyValueStore: store, getIt: sl);
        addTearDown(() async {
          await sl.reset();
        });

        await tester.pumpWidget(
          TradingApp(
            getIt: sl,
            autoStartMarketFeed: true,
          ),
        );
        await tester.pump();
        await tester.pump();

        // Keep MarketBloc subscribed to tickStream while stopping timer ticks
        // so every price update in this scenario is 100% deterministic.
        final MockMarketDataFeed feed = sl<MockMarketDataFeed>();
        feed.stop();
        await tester.pumpAndSettle();

        // Verify all 4 NavigationBar tabs are present.
        expect(find.byType(NavigationBar), findsOneWidget);
        for (final String tabLabel in const <String>[
          'Market',
          'Watchlist',
          'Trade',
          'Holdings',
        ]) {
          expect(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(tabLabel),
            ),
            findsOneWidget,
          );
        }

        // Verify MarketScreen displays all 10 stocks.
        expect(find.byType(MarketScreen), findsOneWidget);
        final Finder marketScrollable = find.descendant(
          of: find.byType(MarketScreen),
          matching: find.byType(Scrollable),
        );
        for (final StockMetadata stock in kMarketStocks) {
          final Finder rowFinder =
              find.byKey(ValueKey<String>('market_row_${stock.symbol}'));
          await tester.scrollUntilVisible(
            rowFinder,
            200,
            scrollable: marketScrollable,
          );
          expect(rowFinder, findsOneWidget);
        }

        // Scroll back to RELIANCE and tap it to open pushed TradeTicketScreen.
        final Finder relianceMarketRow =
            find.byKey(const ValueKey<String>('market_row_RELIANCE'));
        await tester.scrollUntilVisible(
          relianceMarketRow,
          -200,
          scrollable: marketScrollable,
        );
        await tester.ensureVisible(relianceMarketRow);
        await tester.tap(relianceMarketRow);
        await tester.pumpAndSettle();

        expect(find.byType(TradeTicketScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('trade_back_button')),
          findsOneWidget,
        );

        final DropdownButton<String> symbolDropdown = tester.widget<
            DropdownButton<String>>(
          find.byKey(const ValueKey<String>('trade_symbol_selector')),
        );
        expect(symbolDropdown.value, 'RELIANCE');

        final SegmentedButton<OrderSide> sideToggle =
            tester.widget<SegmentedButton<OrderSide>>(
          find.byKey(const ValueKey<String>('trade_side_toggle')),
        );
        expect(sideToggle.selected, const <OrderSide>{OrderSide.buy});

        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_wallet_balance')),
              )
              .data,
          DecimalMath.formatRupees(kInitialWalletBalancePaise),
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_held_quantity')),
              )
              .data,
          '0 Qty',
        );

        // Verify inline validation rejects fractional, zero, negative, and excessive qty.
        final Finder qtyField =
            find.byKey(const ValueKey<String>('trade_quantity_field'));
        final Finder submitButton =
            find.byKey(const ValueKey<String>('trade_submit_button'));

        await tester.enterText(qtyField, '1.5');
        await tester.pump();
        expect(
          find.text('Enter a whole number quantity (no decimals)'),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

        await tester.enterText(qtyField, '0');
        await tester.pump();
        expect(find.text('Quantity must be greater than zero'), findsOneWidget);
        expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

        await tester.enterText(qtyField, '-3');
        await tester.pump();
        expect(find.text('Quantity must be greater than zero'), findsOneWidget);
        expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

        await tester.enterText(qtyField, '1000');
        await tester.pump();
        expect(find.text('Insufficient wallet balance'), findsOneWidget);
        expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);

        // Enter valid quantity "2" and submit buy order.
        final int relianceInitialLtp = feed.getQuote('RELIANCE')!.ltpPaise;
        await tester.enterText(qtyField, '2');
        await tester.pump();
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_order_value')),
              )
              .data,
          DecimalMath.formatRupees(2 * relianceInitialLtp),
        );
        expect(tester.widget<FilledButton>(submitButton).onPressed, isNotNull);

        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        // Verify OrderConfirmationScreen and tap Done.
        expect(find.byType(OrderConfirmationScreen), findsOneWidget);
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('confirmation_symbol')),
              )
              .data,
          'RELIANCE',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('confirmation_quantity')),
              )
              .data,
          '2',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('confirmation_total_value')),
              )
              .data,
          DecimalMath.formatRupees(2 * relianceInitialLtp),
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('confirmation_wallet_after')),
              )
              .data,
          DecimalMath.formatRupees(
            kInitialWalletBalancePaise - (2 * relianceInitialLtp),
          ),
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('order_confirmation_done_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OrderConfirmationScreen), findsNothing);

        // Switch to Holdings tab and verify RELIANCE holding + exact summary sum.
        await _switchTab(tester, 'Holdings');
        expect(find.byType(HoldingsScreen), findsOneWidget);

        final Finder relianceHoldingRow =
            find.byKey(const ValueKey<String>('holding_row_RELIANCE'));
        expect(relianceHoldingRow, findsOneWidget);
        expect(
          find.descendant(
            of: relianceHoldingRow,
            matching: find.text(
              '2 Qty · Avg ${DecimalMath.formatRupees(relianceInitialLtp)}',
            ),
          ),
          findsOneWidget,
        );

        void verifySingleRelianceSummaryConsistency() {
          final String summaryCurrent = tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_current_value')),
              )
              .data!;
          final String summaryPnl = tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_pnl_value')),
              )
              .data!;
          final String rowCurrent = tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('holding_current_RELIANCE')),
              )
              .data!;
          final String rowPnl = tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('holding_pnl_RELIANCE')),
              )
              .data!;

          expect(
            _parseRupeesTextToPaise(summaryCurrent),
            _parseRupeesTextToPaise(rowCurrent),
          );
          expect(
            _parseRupeesTextToPaise(summaryPnl),
            _parseRupeesTextToPaise(rowPnl),
          );
        }

        verifySingleRelianceSummaryConsistency();

        // Emit live price tick and verify Holdings row and summary update live.
        final int relianceTick1 = relianceInitialLtp + 1500;
        feed.emitTickForTest('RELIANCE', relianceTick1);
        await tester.pump();
        await tester.pump();

        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('holding_ltp_RELIANCE')),
              )
              .data,
          'LTP ${DecimalMath.formatRupees(relianceTick1)}',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('holding_current_RELIANCE')),
              )
              .data,
          DecimalMath.formatRupees(2 * relianceTick1),
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('holding_pnl_RELIANCE')),
              )
              .data,
          DecimalMath.formatRupees(3000, withSign: true),
        );
        verifySingleRelianceSummaryConsistency();

        // Tap RELIANCE holding row -> opens TradeTicketScreen pre-filled with RELIANCE + Sell.
        await tester.tap(relianceHoldingRow);
        await tester.pumpAndSettle();

        expect(find.byType(TradeTicketScreen), findsOneWidget);
        expect(
          tester
              .widget<DropdownButton<String>>(
                find.byKey(const ValueKey<String>('trade_symbol_selector')),
              )
              .value,
          'RELIANCE',
        );
        expect(
          tester
              .widget<SegmentedButton<OrderSide>>(
                find.byKey(const ValueKey<String>('trade_side_toggle')),
              )
              .selected,
          const <OrderSide>{OrderSide.sell},
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_held_quantity')),
              )
              .data,
          '2 Qty',
        );

        // Sell 1 share -> confirmation -> Done -> Holdings updates to 1 Qty.
        await tester.enterText(qtyField, '1');
        await tester.pump();
        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(find.byType(OrderConfirmationScreen), findsOneWidget);
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('confirmation_quantity')),
              )
              .data,
          '1',
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('confirmation_side_badge')),
            matching: find.text('SELL'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('order_confirmation_done_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(HoldingsScreen), findsOneWidget);
        expect(
          find.descendant(
            of: relianceHoldingRow,
            matching: find.text(
              '1 Qty · Avg ${DecimalMath.formatRupees(relianceInitialLtp)}',
            ),
          ),
          findsOneWidget,
        );
        verifySingleRelianceSummaryConsistency();

        // Sell remaining 1 share -> Holdings renders empty state.
        await tester.tap(relianceHoldingRow);
        await tester.pumpAndSettle();
        await tester.enterText(qtyField, '1');
        await tester.pump();
        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(find.byType(OrderConfirmationScreen), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('order_confirmation_done_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('holdings_empty_state')),
          findsOneWidget,
        );
        expect(relianceHoldingRow, findsNothing);
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_invested_value')),
              )
              .data,
          '₹0.00',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_current_value')),
              )
              .data,
          '₹0.00',
        );

        // Emit ticks while navigated away from Market tab, then return and verify latest LTP.
        final int relianceTick2 = relianceTick1 + 2500;
        final int tcsTick =
            kMarketStockBySymbol['TCS']!.initialPricePaise - 3000;
        feed.emitTickForTest('RELIANCE', relianceTick2);
        feed.emitTickForTest('TCS', tcsTick);
        await tester.pump();
        await tester.pump();

        await _switchTab(tester, 'Market');
        expect(find.byType(MarketScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('market_row_RELIANCE')),
            matching: find.text(DecimalMath.formatRupees(relianceTick2)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('market_row_TCS')),
            matching: find.text(DecimalMath.formatRupees(tcsTick)),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '2. Full app restart persistence restores custom watchlist, holdings, wallet balance, and order history',
      (WidgetTester tester) async {
        final InMemoryKeyValueStore sharedStore = InMemoryKeyValueStore();

        // --- Session 1 ---
        final GetIt sl1 = GetIt.asNewInstance();
        await configureDependencies(keyValueStore: sharedStore, getIt: sl1);

        await tester.pumpWidget(
          TradingApp(
            getIt: sl1,
            autoStartMarketFeed: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        final MockMarketDataFeed feed1 = sl1<MockMarketDataFeed>();
        feed1.stop();
        await tester.pumpAndSettle();

        // Switch to Watchlist tab, create second watchlist, add TCS, and rename it.
        await _switchTab(tester, 'Watchlist');
        expect(find.byType(WatchlistScreen), findsOneWidget);
        expect(find.text('Primary (5)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('create_watchlist_button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('watchlist_name_field')),
          'Tech Picks',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tech Picks (0)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('add_stock_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('stock_picker_item_TCS')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tech Picks (1)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_more_menu')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('rename_watchlist_menu_item')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('watchlist_name_field')),
          'Bluechip Tech',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Bluechip Tech (1)'), findsOneWidget);

        // Switch to Trade tab, buy 3 shares of INFY, verify reduced wallet & recorded order.
        await _switchTab(tester, 'Trade');
        expect(find.byType(TradeTicketScreen), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('trade_symbol_selector')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('INFY · Infosys Ltd.').last);
        await tester.pumpAndSettle();

        final int infyPricePaise = feed1.getQuote('INFY')!.ltpPaise;
        final int expectedOrderTotal = 3 * infyPricePaise;
        final int expectedWalletAfter =
            kInitialWalletBalancePaise - expectedOrderTotal;

        await tester.enterText(
          find.byKey(const ValueKey<String>('trade_quantity_field')),
          '3',
        );
        await tester.pump();
        final Finder submitButton1 =
            find.byKey(const ValueKey<String>('trade_submit_button'));
        await tester.ensureVisible(submitButton1);
        await tester.tap(submitButton1);
        await tester.pumpAndSettle();

        expect(find.byType(OrderConfirmationScreen), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('order_confirmation_done_button')),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_wallet_balance')),
              )
              .data,
          DecimalMath.formatRupees(expectedWalletAfter),
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_held_quantity')),
              )
              .data,
          '3 Qty',
        );
        final Finder recentOrdersList1 =
            find.byKey(const ValueKey<String>('trade_recent_orders_list'));
        expect(recentOrdersList1, findsOneWidget);
        expect(
          find.descendant(
            of: recentOrdersList1,
            matching: find.text('INFY'),
          ),
          findsOneWidget,
        );

        // Unmount Session 1 widget tree and dispose GetIt session 1.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await sl1.reset();

        // --- Session 2 (Fresh GetIt + Fresh TradingApp with same sharedStore) ---
        final GetIt sl2 = GetIt.asNewInstance();
        await configureDependencies(keyValueStore: sharedStore, getIt: sl2);
        addTearDown(() async {
          await sl2.reset();
        });

        await tester.pumpWidget(
          TradingApp(
            getIt: sl2,
            autoStartMarketFeed: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        sl2<MockMarketDataFeed>().stop();
        await tester.pumpAndSettle();

        // Verify custom watchlist + TCS are restored.
        await _switchTab(tester, 'Watchlist');
        expect(find.text('Primary (5)'), findsOneWidget);
        expect(find.text('Bluechip Tech (1)'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(WatchlistScreen),
            matching: find.text('TCS'),
          ),
          findsOneWidget,
        );

        // Verify INFY holding (3 qty) is restored on HoldingsScreen.
        await _switchTab(tester, 'Holdings');
        final Finder infyHoldingRow =
            find.byKey(const ValueKey<String>('holding_row_INFY'));
        expect(infyHoldingRow, findsOneWidget);
        expect(
          find.descendant(
            of: infyHoldingRow,
            matching: find.text(
              '3 Qty · Avg ${DecimalMath.formatRupees(infyPricePaise)}',
            ),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_invested_value')),
              )
              .data,
          DecimalMath.formatRupees(expectedOrderTotal),
        );

        // Verify reduced wallet balance and Recent Orders history are restored on Trade tab.
        await _switchTab(tester, 'Trade');
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_wallet_balance')),
              )
              .data,
          DecimalMath.formatRupees(expectedWalletAfter),
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('trade_symbol_selector')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('INFY · Infosys Ltd.').last);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('trade_held_quantity')),
              )
              .data,
          '3 Qty',
        );

        final Finder recentOrdersList2 =
            find.byKey(const ValueKey<String>('trade_recent_orders_list'));
        expect(recentOrdersList2, findsOneWidget);
        expect(
          find.descendant(
            of: recentOrdersList2,
            matching: find.text('INFY'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: recentOrdersList2,
            matching: find.text('BUY'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: recentOrdersList2,
            matching: find.textContaining(
              '3 × ${DecimalMath.formatRupees(infyPricePaise)}',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: recentOrdersList2,
            matching: find.text(DecimalMath.formatRupees(expectedOrderTotal)),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '3. 10-stock stress test (100 ticks/sec) with all 10 stocks held keeps zero exceptions and exact PortfolioSummary == sum(rows)',
      (WidgetTester tester) async {
        final GetIt sl = GetIt.asNewInstance();
        final InMemoryKeyValueStore store = InMemoryKeyValueStore();
        await configureDependencies(keyValueStore: store, getIt: sl);
        addTearDown(() async {
          await sl.reset();
        });

        // Seed all 10 stocks in HoldingsRepository.
        final HoldingsRepository holdingsRepository = sl<HoldingsRepository>();
        int expectedTotalInvestedPaise = 0;
        for (int i = 0; i < kMarketStocks.length; i++) {
          final StockMetadata stock = kMarketStocks[i];
          final int qty = i + 1;
          final int totalCost = qty * (stock.initialPricePaise - 250);
          expectedTotalInvestedPaise += totalCost;
          await holdingsRepository.upsertHolding(
            Holding(
              symbol: stock.symbol,
              quantity: qty,
              totalCostPaise: totalCost,
            ),
          );
        }

        await tester.pumpWidget(
          TradingApp(
            getIt: sl,
            autoStartMarketFeed: true,
          ),
        );
        await tester.pump();
        await tester.pump();

        // Select 10 ticks/sec/stock (100 ticks/sec overall > 50 ticks/sec).
        await tester.tap(find.byKey(const ValueKey<String>('tick_rate_10')));
        await tester.pump();
        expect(find.text('100 ticks/sec total'), findsOneWidget);

        // Pump 30 frames (600ms) on MarketScreen under 100 ticks/sec burst.
        for (int i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(tester.takeException(), isNull);

        // Switch to Holdings tab while feed is still streaming and pump 40 frames (800ms).
        await _switchTab(tester, 'Holdings', settle: false);
        expect(find.byType(HoldingsScreen), findsOneWidget);
        for (int i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(tester.takeException(), isNull);

        // Stop feed and settle UI animations before verifying exact consistency.
        sl<MockMarketDataFeed>().stop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey<String>('summary_invested_value')),
              )
              .data,
          DecimalMath.formatRupees(expectedTotalInvestedPaise),
        );

        // Sort alphabetically so scrolling downward visits all 10 held rows cleanly.
        await tester.tap(
          find.byKey(const ValueKey<String>('holdings_sort_symbol')),
        );
        await tester.pumpAndSettle();

        final List<String> sortedSymbols = kMarketStocks
            .map((StockMetadata s) => s.symbol)
            .toList()
          ..sort();

        final Finder holdingsScrollable = find.descendant(
          of: find.byType(HoldingsScreen),
          matching: find.byType(Scrollable),
        );

        int sumRowCurrentPaise = 0;
        int sumRowPnlPaise = 0;

        for (final String symbol in sortedSymbols) {
          final Finder rowFinder =
              find.byKey(ValueKey<String>('holding_row_$symbol'));
          await tester.scrollUntilVisible(
            rowFinder,
            150,
            scrollable: holdingsScrollable,
          );
          expect(rowFinder, findsOneWidget);

          final String rowCurrentStr = tester
              .widget<Text>(
                find.byKey(ValueKey<String>('holding_current_$symbol')),
              )
              .data!;
          final String rowPnlStr = tester
              .widget<Text>(
                find.byKey(ValueKey<String>('holding_pnl_$symbol')),
              )
              .data!;

          sumRowCurrentPaise += _parseRupeesTextToPaise(rowCurrentStr);
          sumRowPnlPaise += _parseRupeesTextToPaise(rowPnlStr);
        }

        final String summaryCurrentStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('summary_current_value')),
            )
            .data!;
        final String summaryPnlStr = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('summary_pnl_value')),
            )
            .data!;

        expect(_parseRupeesTextToPaise(summaryCurrentStr), sumRowCurrentPaise);
        expect(_parseRupeesTextToPaise(summaryPnlStr), sumRowPnlPaise);
        expect(
          sumRowCurrentPaise - expectedTotalInvestedPaise,
          sumRowPnlPaise,
        );
      },
    );
  });
}
