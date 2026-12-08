# PulseTrade — Flutter Trading App

A real-time simulated NSE equities trading application built with Flutter, BLoC clean architecture, exact integer-paise arithmetic, atomic local persistence, and cell-level UI rebuild isolation.

## Environment

- **Flutter SDK:** `3.50.2` (`stable` channel)
- **Dart SDK:** `3.14.2`

## Features

1. **Market (`MarketScreen`)**
   - Streams live quotes for 10 NSE stocks (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`).
   - Configurable feed rate selector (`5/s`, `10/s`, `20/s` per stock — `50`, `100`, `200` total ticks/sec).
   - Directional flash animations (`PriceFlashCell`) on price ticks (green flash on uptick, red flash on downtick) with tabular numerals (`FontFeature.tabularFigures()`).
   - Tapping any stock opens a pre-filled **Buy** order ticket.

2. **Watchlist (`WatchlistScreen`)**
   - Multiple watchlists with create, rename, delete, switch, add/remove stock, and drag-to-reorder persistence (`SharedPreferences`).
   - Seeds a default `Primary` watchlist on first launch.
   - Shares the same live `MarketBloc` quote stream via cell-level `BlocSelector` isolation.
   - Tapping any stock opens a pre-filled **Buy** order ticket.

3. **Trade Ticket (`TradeTicketScreen` & `OrderConfirmationScreen`)**
   - Live wallet balance (`₹5,00,000.00` initial balance), held quantity for the selected symbol, 10-stock selector, live LTP, and `Buy` / `Sell` segmented toggle.
   - Strict whole-share integer validation (`DecimalMath.parseQuantity`) with inline errors for empty, fractional, zero/negative, insufficient wallet balance, and insufficient held quantity.
   - Executes orders atomically against `PortfolioPersistenceStore` using the live quote from `MarketRepository`, then navigates to `OrderConfirmationScreen` and records recent orders.

4. **Holdings (`HoldingsScreen`)**
   - Portfolio summary card (`Invested`, `Current Value`, `Total P&L` & `%`) computed with exact integer-paise arithmetic.
   - Live per-holding rows sorted by `P&L`, `Symbol`, or `Value` (ascending/descending toggle).
   - Tapping any holding opens a pre-filled **Sell** order ticket.

---

## Architecture Overview

### Clean Architecture + BLoC (`data` / `domain` / `presentation`)
Each feature (`market`, `watchlist`, `trade_ticket`, `holdings`) is organized into:
- `domain/`: pure Dart entities, repository contracts, and use cases (`ExecuteTradeOrderUseCase`).
- `data/`: local data sources, simulated market feed, and repository implementations.
- `presentation/`: `Bloc` / `Event` / `State` classes, screens, and fine-grained widgets.

### Root-Scoped `MultiBlocProvider` & Active-Tab Mounting
- `TradingApp` (`lib/app.dart`) provides `MarketBloc`, `WatchlistBloc`, `HoldingsBloc`, and `TradeTicketBloc` at the application root above `MaterialApp`.
- `MainShellScreen` renders **only the active tab** in its `Scaffold.body` (without `IndexedStack`), so hidden tabs unmount cleanly and perform zero offscreen widget rebuilds while live quotes, watchlists, holdings, and order state remain active in the root BLoCs.

### Dependency Injection (`get_it`)
- `configureDependencies` in `lib/core/di/service_locator.dart` registers `KeyValueStore` (`SharedPreferencesKeyValueStore` in production, injectable `InMemoryKeyValueStore` in tests), `PortfolioPersistenceStore`, and each feature module via `registerMarketDependencies`, `registerWatchlistDependencies`, `registerHoldingsDependencies`, and `registerTradeTicketDependencies`.

### Cell-Level `BlocSelector` Rebuild Isolation
- `MarketStockRow`, `WatchlistStockRow`, and `HoldingsScreen` isolate dynamic price/valuation cells inside `BlocSelector<..., StockQuote?>` / `BlocSelector<..., HoldingValuation?>` keyed per symbol.
- When `INFY` ticks, only `INFY`'s dynamic `PriceFlashCell` rebuilds; static identity cells and all other stock rows perform zero extra rebuilds.

### Single-Source-of-Truth `MockMarketDataFeed`
- `MockMarketDataFeed` (`lib/features/market/data/datasources/mock_market_data_feed.dart`) maintains a single authoritative `Map<String, StockQuote>` and broadcasts both `tickStream` and `quotesStream`.
- Prices evolve via a bounded random walk clamped around `previousClosePaise` with monotonic `tickSequence` counters and round-robin scheduling capped at 20ms frame cadence (`>= 50` ticks/sec up to `200` ticks/sec).

### Pure-Dart `BigInt` `DecimalMath` (Zero Float Drift)
- All monetary values are stored in integer **paise** (`100` paise = `₹1.00`) and percentages in **hundredths of a percent** (`100` = `1.00%`).
- `DecimalMath` (`lib/core/utils/decimal_math.dart`) performs multiplication, average-cost calculation, proportional sold-cost reduction, and percentage rounding using `BigInt` with half-up rounding and formats output using Indian comma grouping (`₹X,XX,XXX.XX`).

### Atomic `PortfolioPersistenceStore`
- `PortfolioPersistenceStore` (`lib/core/storage/portfolio_persistence_store.dart`) wraps `KeyValueStore` (`SharedPreferences` in production) with an async serialized transaction queue (`runTransaction`), preventing concurrent read-modify-write races across wallet balance, holdings, and order history.
- Malformed or unknown-symbol JSON entries are safely skipped during recovery, falling back cleanly when storage is corrupted or empty.

---

## Folder Structure

```text
lib/
├── app.dart
├── main.dart
├── core/
│   ├── constants/
│   │   └── market_stocks.dart
│   ├── di/
│   │   └── service_locator.dart
│   ├── storage/
│   │   ├── key_value_store.dart
│   │   └── portfolio_persistence_store.dart
│   ├── theme/
│   │   └── app_theme.dart
│   └── utils/
│       └── decimal_math.dart
└── features/
    ├── holdings/
    │   ├── holdings_di.dart
    │   ├── data/
    │   │   ├── datasources/holdings_local_data_source.dart
    │   │   └── repositories/holdings_repository_impl.dart
    │   ├── domain/
    │   │   ├── entities/
    │   │   │   ├── holding.dart
    │   │   │   ├── holding_valuation.dart
    │   │   │   └── portfolio_summary.dart
    │   │   └── repositories/holdings_repository.dart
    │   └── presentation/
    │       ├── bloc/
    │       │   ├── holdings_bloc.dart
    │       │   ├── holdings_event.dart
    │       │   └── holdings_state.dart
    │       ├── screens/holdings_screen.dart
    │       └── widgets/
    │           ├── holding_row.dart
    │           └── portfolio_summary_card.dart
    ├── market/
    │   ├── market_di.dart
    │   ├── data/
    │   │   ├── datasources/mock_market_data_feed.dart
    │   │   └── repositories/market_repository_impl.dart
    │   ├── domain/
    │   │   ├── entities/
    │   │   │   ├── market_tick.dart
    │   │   │   └── stock_quote.dart
    │   │   └── repositories/market_repository.dart
    │   └── presentation/
    │       ├── bloc/
    │       │   ├── market_bloc.dart
    │       │   ├── market_event.dart
    │       │   └── market_state.dart
    │       ├── screens/market_screen.dart
    │       └── widgets/
    │           ├── market_stock_row.dart
    │           └── price_flash_cell.dart
    ├── trade_ticket/
    │   ├── trade_ticket_di.dart
    │   ├── data/
    │   │   ├── datasources/
    │   │   │   ├── order_local_data_source.dart
    │   │   │   └── wallet_local_data_source.dart
    │   │   └── repositories/
    │   │       ├── order_repository_impl.dart
    │   │       └── wallet_repository_impl.dart
    │   ├── domain/
    │   │   ├── entities/
    │   │   │   ├── order.dart
    │   │   │   └── wallet.dart
    │   │   ├── repositories/
    │   │   │   ├── order_repository.dart
    │   │   │   └── wallet_repository.dart
    │   │   └── usecases/execute_trade_order.dart
    │   └── presentation/
    │       ├── bloc/
    │       │   ├── trade_ticket_bloc.dart
    │       │   ├── trade_ticket_event.dart
    │       │   └── trade_ticket_state.dart
    │       └── screens/
    │           ├── order_confirmation_screen.dart
    │           └── trade_ticket_screen.dart
    └── watchlist/
        ├── watchlist_di.dart
        ├── data/
        │   ├── datasources/watchlist_local_data_source.dart
        │   └── repositories/watchlist_repository_impl.dart
        ├── domain/
        │   ├── entities/watchlist.dart
        │   └── repositories/watchlist_repository.dart
        └── presentation/
            ├── bloc/
            │   ├── watchlist_bloc.dart
            │   ├── watchlist_event.dart
            │   └── watchlist_state.dart
            ├── screens/watchlist_screen.dart
            └── widgets/
                ├── stock_picker_sheet.dart
                ├── watchlist_dialogs.dart
                └── watchlist_stock_row.dart

test/
├── widget_test.dart
├── core/
│   ├── decimal_math_test.dart
│   └── portfolio_persistence_store_test.dart
├── integration/
│   └── app_end_to_end_test.dart
├── regression/
│   ├── concurrency_and_tick_race_test.dart
│   ├── decimal_and_trade_edge_cases_test.dart
│   └── ui_lifecycle_edge_cases_test.dart
└── features/
    ├── holdings/
    │   ├── holdings_bloc_test.dart
    │   ├── holdings_repository_test.dart
    │   └── holdings_screen_widget_test.dart
    ├── market/
    │   ├── market_bloc_test.dart
    │   ├── market_screen_widget_test.dart
    │   └── mock_market_data_feed_test.dart
    ├── trade_ticket/
    │   ├── execute_trade_order_test.dart
    │   ├── trade_ticket_bloc_test.dart
    │   ├── trade_ticket_screen_widget_test.dart
    │   └── wallet_order_repository_test.dart
    └── watchlist/
        ├── watchlist_bloc_test.dart
        ├── watchlist_repository_test.dart
        └── watchlist_screen_widget_test.dart
```

---

## Running, Testing, and Building

### 1. Install Dependencies
```bash
flutter pub get
```

### 2. Static Analysis
```bash
flutter analyze
```

### 3. Run Unit & Widget Tests
```bash
flutter test
```

### 4. Run the App
```bash
flutter run
```

### 5. Build Release APK
```bash
flutter build apk --release
```
The release APK is generated at:
```text
build/app/outputs/flutter-apk/app-release.apk
```
