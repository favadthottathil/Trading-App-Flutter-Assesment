import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

void main() {
  group('MockMarketDataFeed initialization', () {
    test('initializes all 10 market stocks with expected initial quotes', () {
      final DateTime fixedNow = DateTime(2026, 1, 1, 9, 15);
      final MockMarketDataFeed feed = MockMarketDataFeed(now: () => fixedNow);
      addTearDown(feed.dispose);

      final Map<String, StockQuote> quotes = feed.currentQuotes;
      expect(quotes.length, kMarketStocks.length);
      expect(quotes.length, 10);

      for (final StockMetadata stock in kMarketStocks) {
        final StockQuote? quote = quotes[stock.symbol];
        expect(quote, isNotNull);
        expect(quote!.symbol, stock.symbol);
        expect(quote.companyName, stock.companyName);
        expect(quote.ltpPaise, stock.initialPricePaise);
        expect(quote.previousClosePaise, stock.initialPricePaise);
        expect(quote.lastTickDirection, PriceDirection.unchanged);
        expect(quote.tickSequence, 0);
        expect(quote.changePaise, 0);
        expect(quote.changePercentHundredths, 0);
        expect(quote.updatedAt, fixedNow);
      }

      expect(
        () => quotes['INFY'] = quotes['INFY']!,
        throwsUnsupportedError,
      );
    });
  });

  group('MockMarketDataFeed tick rate & streaming', () {
    testWidgets(
      'emits >= 5 ticks/sec per stock (>= 50 ticks/sec overall) at default rate',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed(
          ticksPerSecondPerStock: 5,
          random: math.Random(42),
        );
        final List<MarketTick> ticks = <MarketTick>[];
        final StreamSubscription<MarketTick> sub =
            feed.tickStream.listen(ticks.add);

        feed.start();
        for (int i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        await sub.cancel();
        feed.dispose();

        expect(ticks.length, greaterThanOrEqualTo(50));
        final Map<String, int> perSymbolCounts = <String, int>{};
        for (final MarketTick tick in ticks) {
          perSymbolCounts[tick.symbol] =
              (perSymbolCounts[tick.symbol] ?? 0) + 1;
          expect(tick.direction, isNot(PriceDirection.unchanged));
        }
        expect(perSymbolCounts.length, kMarketStocks.length);
        for (final StockMetadata stock in kMarketStocks) {
          expect(
            perSymbolCounts[stock.symbol],
            greaterThanOrEqualTo(5),
            reason: 'Expected >= 5 ticks/sec for ${stock.symbol}',
          );
        }
      },
    );

    testWidgets(
      'emits >= 10 ticks/sec per stock (>= 100 ticks/sec overall) when rate is 10',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed(
          ticksPerSecondPerStock: 5,
          random: math.Random(7),
        );
        final List<MarketTick> ticks = <MarketTick>[];
        final StreamSubscription<MarketTick> sub =
            feed.tickStream.listen(ticks.add);

        feed.start();
        feed.setTickRate(10);
        expect(feed.ticksPerSecondPerStock, 10);

        for (int i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }

        await sub.cancel();
        feed.dispose();

        expect(ticks.length, greaterThanOrEqualTo(100));
        final Map<String, int> perSymbolCounts = <String, int>{};
        for (final MarketTick tick in ticks) {
          perSymbolCounts[tick.symbol] =
              (perSymbolCounts[tick.symbol] ?? 0) + 1;
        }
        expect(perSymbolCounts.length, kMarketStocks.length);
        for (final StockMetadata stock in kMarketStocks) {
          expect(
            perSymbolCounts[stock.symbol],
            greaterThanOrEqualTo(10),
            reason: 'Expected >= 10 ticks/sec for ${stock.symbol}',
          );
        }
      },
    );

    test('emits ticks on real timer and stops cleanly', () async {
      final MockMarketDataFeed feed = MockMarketDataFeed(
        ticksPerSecondPerStock: 10,
        random: math.Random(123),
      );
      addTearDown(feed.dispose);

      final List<MarketTick> ticks = <MarketTick>[];
      final StreamSubscription<MarketTick> sub =
          feed.tickStream.listen(ticks.add);
      addTearDown(sub.cancel);

      feed.start();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      feed.stop();

      final int countAfterStop = ticks.length;
      expect(countAfterStop, greaterThan(0));

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(ticks.length, countAfterStop);
    });

    test('clamps tick rate to 1..50', () {
      final MockMarketDataFeed feed =
          MockMarketDataFeed(ticksPerSecondPerStock: 0);
      addTearDown(feed.dispose);

      expect(feed.ticksPerSecondPerStock, 1);

      feed.setTickRate(100);
      expect(feed.ticksPerSecondPerStock, 50);

      feed.setTickRate(-5);
      expect(feed.ticksPerSecondPerStock, 1);
    });
  });

  group('MockMarketDataFeed random walk & emitTickForTest', () {
    test('emitTickForTest updates direction, tickSequence, and skips unchanged',
        () async {
      final MockMarketDataFeed feed = MockMarketDataFeed();
      addTearDown(feed.dispose);

      final List<MarketTick> ticks = <MarketTick>[];
      final List<Map<String, StockQuote>> snapshots =
          <Map<String, StockQuote>>[];
      final StreamSubscription<MarketTick> tickSub =
          feed.tickStream.listen(ticks.add);
      final StreamSubscription<Map<String, StockQuote>> quoteSub =
          feed.quotesStream.listen(snapshots.add);
      addTearDown(tickSub.cancel);
      addTearDown(quoteSub.cancel);

      final int initialInfy = feed.getQuote('INFY')!.ltpPaise;

      // Up tick
      feed.emitTickForTest('INFY', initialInfy + 250);
      await Future<void>.delayed(Duration.zero);

      StockQuote infyQuote = feed.getQuote('INFY')!;
      expect(infyQuote.ltpPaise, initialInfy + 250);
      expect(infyQuote.lastTickDirection, PriceDirection.up);
      expect(infyQuote.tickSequence, 1);

      // Down tick
      feed.emitTickForTest('INFY', initialInfy - 100);
      await Future<void>.delayed(Duration.zero);

      infyQuote = feed.getQuote('INFY')!;
      expect(infyQuote.ltpPaise, initialInfy - 100);
      expect(infyQuote.lastTickDirection, PriceDirection.down);
      expect(infyQuote.tickSequence, 2);

      // Unchanged tick (delta == 0) does NOT increment tickSequence
      feed.emitTickForTest('INFY', initialInfy - 100);
      await Future<void>.delayed(Duration.zero);

      infyQuote = feed.getQuote('INFY')!;
      expect(infyQuote.ltpPaise, initialInfy - 100);
      expect(infyQuote.lastTickDirection, PriceDirection.unchanged);
      expect(infyQuote.tickSequence, 2);

      expect(ticks.length, 3);
      expect(ticks[0].direction, PriceDirection.up);
      expect(ticks[1].direction, PriceDirection.down);
      expect(ticks[2].direction, PriceDirection.unchanged);
      expect(snapshots.length, 3);
    });

    testWidgets(
      'keeps prices clamped within [50%..200%] of previousClosePaise and >= 100 paise',
      (WidgetTester tester) async {
        final MockMarketDataFeed feed = MockMarketDataFeed(
          ticksPerSecondPerStock: 50,
          random: math.Random(99),
        );

        // Start near extreme bounds to verify clamping and non-zero bounce.
        final int itcPrevClose = feed.getQuote('ITC')!.previousClosePaise;
        feed.emitTickForTest('ITC', itcPrevClose * 2);
        final int sbinPrevClose = feed.getQuote('SBIN')!.previousClosePaise;
        feed.emitTickForTest('SBIN', (sbinPrevClose + 1) ~/ 2);

        feed.start();
        for (int i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        feed.dispose();

        for (final StockMetadata stock in kMarketStocks) {
          final StockQuote quote = feed.getQuote(stock.symbol)!;
          final int minAllowed =
              math.max(100, (quote.previousClosePaise + 1) ~/ 2);
          final int maxAllowed = quote.previousClosePaise * 2;
          expect(
            quote.ltpPaise,
            inInclusiveRange(minAllowed, maxAllowed),
            reason: '${stock.symbol} exceeded clamp bounds',
          );
          expect(quote.tickSequence, greaterThan(0));
        }
      },
    );
  });
}
