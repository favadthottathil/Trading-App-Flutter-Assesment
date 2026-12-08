import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/data/repositories/market_repository_impl.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/watchlist/data/datasources/watchlist_local_data_source.dart';
import 'package:trading_app/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/screens/watchlist_screen.dart';
import 'package:trading_app/features/watchlist/presentation/widgets/watchlist_stock_row.dart';

class _TestHarness {
  _TestHarness({Map<String, String>? initialStore})
      : kvStore = InMemoryKeyValueStore(initialStore),
        feed = MockMarketDataFeed() {
    marketRepository = MarketRepositoryImpl(feed: feed);
    marketBloc = MarketBloc(repository: marketRepository);
    watchlistRepository = WatchlistRepositoryImpl(
      WatchlistLocalDataSource(kvStore),
    );
    watchlistBloc = WatchlistBloc(repository: watchlistRepository);
  }

  final InMemoryKeyValueStore kvStore;
  final MockMarketDataFeed feed;
  late final MarketRepositoryImpl marketRepository;
  late final MarketBloc marketBloc;
  late final WatchlistRepositoryImpl watchlistRepository;
  late final WatchlistBloc watchlistBloc;

  Future<void> dispose() async {
    await watchlistBloc.close();
    await marketBloc.close();
    marketRepository.dispose();
  }

  Widget buildApp({void Function(String symbol)? onStockTap}) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<MarketBloc>.value(value: marketBloc),
          BlocProvider<WatchlistBloc>.value(value: watchlistBloc),
        ],
        child: WatchlistScreen(onStockTap: onStockTap),
      ),
    );
  }
}

void main() {
  group('WatchlistScreen CRUD dialogs & empty states', () {
    testWidgets(
      'supports create (with blank rejection), rename, delete to empty state, and recreate',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        harness.watchlistBloc.add(const WatchlistLoadRequested());
        await tester.pumpWidget(harness.buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Primary (5)'), findsOneWidget);

        // 1. Open Create Watchlist dialog, validate blank rejection, then create.
        await tester.tap(
          find.byKey(const ValueKey<String>('create_watchlist_button')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('watchlist_name_field')),
          '   ',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pump();
        expect(find.text('Watchlist name cannot be empty'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey<String>('watchlist_name_field')),
          'Banking Focus',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Banking Focus (0)'), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('empty_stocks_state')), findsOneWidget);

        // 2. Rename active watchlist ('Banking Focus' -> 'Top Banks').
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
          'Top Banks',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Top Banks (0)'), findsOneWidget);

        // 3. Delete 'Top Banks' -> falls back to 'Primary'; delete 'Primary' -> empty state.
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_more_menu')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('delete_watchlist_menu_item')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>('watchlist_delete_confirm_button'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Primary (5)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_more_menu')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('delete_watchlist_menu_item')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>('watchlist_delete_confirm_button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('empty_watchlists_state')),
          findsOneWidget,
        );

        // 4. Create from empty state button.
        await tester.tap(
          find.byKey(const ValueKey<String>('empty_create_watchlist_button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('watchlist_name_field')),
          'Fresh List',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('watchlist_dialog_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Fresh List (0)'), findsOneWidget);
      },
    );
  });

  group('StockPickerSheet duplicate guard & 10-stock list', () {
    testWidgets(
      'lists all 10 stocks, guards duplicates, and adds new stock to active watchlist',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        harness.watchlistBloc.add(const WatchlistLoadRequested());
        await tester.pumpWidget(harness.buildApp());
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('add_stock_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Select from ${kMarketStocks.length} NSE stocks'),
          findsOneWidget,
        );

        // Already-added stocks show 'Added' badge and ignore taps.
        expect(
          find.byKey(const ValueKey<String>('stock_picker_added_RELIANCE')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('stock_picker_item_RELIANCE')),
        );
        await tester.pumpAndSettle();
        // Sheet stays open because RELIANCE was already added.
        expect(
          find.byKey(const ValueKey<String>('stock_picker_item_RELIANCE')),
          findsOneWidget,
        );
        expect(
          harness.watchlistBloc.state.activeWatchlist!.symbols,
          hasLength(5),
        );

        // Verify all 10 stocks are present by scrolling to the last stock ('AXISBANK') and adding it.
        final Finder axisFinder = find.byKey(
          ValueKey<String>('stock_picker_item_${kMarketStocks.last.symbol}'),
        );
        await tester.scrollUntilVisible(
          axisFinder,
          200,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(axisFinder, findsOneWidget);

        await tester.ensureVisible(axisFinder);
        await tester.tap(axisFinder);
        await tester.pumpAndSettle();

        expect(
          harness.watchlistBloc.state.activeWatchlist!.symbols,
          contains(kMarketStocks.last.symbol),
        );
        expect(find.text('Primary (6)'), findsOneWidget);
      },
    );
  });

  group('Drag-reordering & live MarketBloc bindings', () {
    testWidgets(
      'drag-reorders stocks and preserves live BlocSelector price bindings for moved symbol',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        harness.marketBloc.add(const MarketStarted());
        harness.watchlistBloc.add(const WatchlistLoadRequested());
        await tester.pumpWidget(harness.buildApp());
        await tester.pump();
        await tester.pump();
        harness.feed.stop();
        await tester.pumpAndSettle();

        final List<String> initialOrder =
            harness.watchlistBloc.state.activeWatchlist!.symbols;
        expect(
          initialOrder,
          const <String>['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'ICICIBANK'],
        );

        // Drag RELIANCE down past TCS and INFY.
        await tester.drag(
          find.byKey(const ValueKey<String>('watchlist_drag_primary_RELIANCE')),
          const Offset(0, 150),
        );
        await tester.pumpAndSettle();

        final List<String> reordered =
            harness.watchlistBloc.state.activeWatchlist!.symbols;
        expect(reordered.first, isNot('RELIANCE'));
        final int newRelianceIndex = reordered.indexOf('RELIANCE');
        expect(newRelianceIndex, greaterThan(0));

        // Emit a tick for the moved RELIANCE symbol and verify live UI update.
        final int updatedPrice =
            harness.feed.getQuote('RELIANCE')!.ltpPaise + 1250;
        harness.feed.emitTickForTest('RELIANCE', updatedPrice);
        await tester.pump();
        await tester.pump();

        final Finder movedRow = find.byKey(
          const ValueKey<String>('primary_RELIANCE'),
        );
        expect(movedRow, findsOneWidget);
        expect(
          find.descendant(
            of: movedRow,
            matching: find.text(DecimalMath.formatRupees(updatedPrice)),
          ),
          findsOneWidget,
        );

        harness.marketBloc.add(const MarketStopped());
        await tester.pumpAndSettle();
      },
    );
  });

  group('Stock removal unmounting & cell isolation', () {
    testWidgets(
      'removing stock unmounts its BlocSelector and stops subsequent dynamic cell rebuilds',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        int relianceDynamicBuilds = 0;
        int tcsDynamicBuilds = 0;
        List<String> symbols = <String>['RELIANCE', 'TCS'];

        late StateSetter setHostState;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: BlocProvider<MarketBloc>.value(
              value: harness.marketBloc,
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    setHostState = setState;
                    return Column(
                      children: symbols
                          .map(
                            (String symbol) => WatchlistStockRow(
                              key: ValueKey<String>('primary_$symbol'),
                              watchlistId: 'primary',
                              symbol: symbol,
                              onDynamicCellBuild: symbol == 'RELIANCE'
                                  ? () => relianceDynamicBuilds++
                                  : () => tcsDynamicBuilds++,
                              onRemove: () {
                                setState(() {
                                  symbols = symbols
                                      .where((String s) => s != symbol)
                                      .toList();
                                });
                              },
                            ),
                          )
                          .toList(growable: false),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        harness.marketBloc.add(const MarketStarted());
        await tester.pump();
        await tester.pump();
        harness.feed.stop();

        expect(relianceDynamicBuilds, 1);
        expect(tcsDynamicBuilds, 1);

        // Tick RELIANCE once while mounted -> dynamic cell builds again.
        final int relBase = harness.feed.getQuote('RELIANCE')!.ltpPaise;
        harness.feed.emitTickForTest('RELIANCE', relBase + 100);
        await tester.pump();
        await tester.pump();
        expect(relianceDynamicBuilds, 2);
        expect(tcsDynamicBuilds, 1);

        // Remove RELIANCE -> row & BlocSelector unmount immediately.
        setHostState(() {
          symbols = <String>['TCS'];
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('primary_RELIANCE')),
          findsNothing,
        );

        // Subsequent RELIANCE ticks do NOT trigger any rebuilds on unmounted cell.
        harness.feed.emitTickForTest('RELIANCE', relBase + 300);
        await tester.pump();
        await tester.pump();
        harness.feed.emitTickForTest('RELIANCE', relBase + 500);
        await tester.pump();
        await tester.pump();
        expect(relianceDynamicBuilds, 2);

        // TCS still updates live.
        final int tcsBase = harness.feed.getQuote('TCS')!.ltpPaise;
        harness.feed.emitTickForTest('TCS', tcsBase + 200);
        await tester.pump();
        await tester.pump();
        expect(tcsDynamicBuilds, 2);

        harness.marketBloc.add(const MarketStopped());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'removing stock in WatchlistScreen unmounts row and removes from persistence',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        harness.marketBloc.add(const MarketStarted());
        harness.watchlistBloc.add(const WatchlistLoadRequested());
        await tester.pumpWidget(harness.buildApp());
        await tester.pump();
        await tester.pump();
        harness.feed.stop();
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(
            const ValueKey<String>('watchlist_remove_primary_RELIANCE'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('primary_RELIANCE')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('price_flash_box_RELIANCE')),
          findsNothing,
        );
        expect(
          harness.watchlistBloc.state.activeWatchlist!.symbols,
          isNot(contains('RELIANCE')),
        );

        // Emitting ticks for removed symbol throws no error and does not mount it.
        final int relBase = harness.feed.getQuote('RELIANCE')!.ltpPaise;
        harness.feed.emitTickForTest('RELIANCE', relBase + 500);
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('price_flash_box_RELIANCE')),
          findsNothing,
        );

        harness.marketBloc.add(const MarketStopped());
        await tester.pumpAndSettle();
      },
    );
  });

  group('Shared stock across multiple watchlists & row tap callback', () {
    testWidgets(
      'displays identical live prices for a shared symbol across 2 watchlists',
      (WidgetTester tester) async {
        final _TestHarness harness = _TestHarness();
        addTearDown(harness.dispose);

        final DateTime now = DateTime.utc(2026, 6, 1, 9, 15);
        await harness.watchlistRepository.saveWatchlists(<Watchlist>[
          Watchlist(
            id: 'wl-1',
            name: 'Alpha',
            symbols: const <String>['INFY', 'RELIANCE'],
            createdAt: now,
            updatedAt: now,
          ),
          Watchlist(
            id: 'wl-2',
            name: 'Beta',
            symbols: const <String>['INFY', 'TCS'],
            createdAt: now,
            updatedAt: now,
          ),
        ]);
        await harness.watchlistRepository.saveActiveWatchlistId('wl-1');

        harness.marketBloc.add(const MarketStarted());
        harness.watchlistBloc.add(const WatchlistLoadRequested());
        await tester.pumpWidget(harness.buildApp());
        await tester.pump();
        await tester.pump();
        harness.feed.stop();
        await tester.pumpAndSettle();

        final int price1 = harness.feed.getQuote('INFY')!.ltpPaise + 450;
        harness.feed.emitTickForTest('INFY', price1);
        await tester.pump();
        await tester.pump();
        expect(find.text(DecimalMath.formatRupees(price1)), findsOneWidget);

        // Switch to Beta watchlist and confirm identical live price.
        await tester.tap(find.byKey(const ValueKey<String>('watchlist_chip_wl-2')));
        await tester.pumpAndSettle();
        expect(find.text(DecimalMath.formatRupees(price1)), findsOneWidget);

        // Tick again while viewing Beta, then switch back to Alpha and confirm identical price.
        final int price2 = price1 + 325;
        harness.feed.emitTickForTest('INFY', price2);
        await tester.pump();
        await tester.pump();
        expect(find.text(DecimalMath.formatRupees(price2)), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey<String>('watchlist_chip_wl-1')));
        await tester.pumpAndSettle();
        expect(find.text(DecimalMath.formatRupees(price2)), findsOneWidget);

        harness.marketBloc.add(const MarketStopped());
        await tester.pumpAndSettle();
      },
    );

    testWidgets('tapping a stock row invokes onStockTap with symbol',
        (WidgetTester tester) async {
      final _TestHarness harness = _TestHarness();
      addTearDown(harness.dispose);

      String? tappedSymbol;
      harness.watchlistBloc.add(const WatchlistLoadRequested());
      await tester.pumpWidget(
        harness.buildApp(
          onStockTap: (String symbol) => tappedSymbol = symbol,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('primary_INFY')));
      await tester.pump();

      expect(tappedSymbol, 'INFY');
    });
  });
}
