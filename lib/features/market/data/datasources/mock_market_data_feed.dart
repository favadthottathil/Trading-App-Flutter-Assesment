import 'dart:async';
import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

class MockMarketDataFeed {
  MockMarketDataFeed({
    int ticksPerSecondPerStock = 5,
    math.Random? random,
    DateTime Function()? now,
  })  : _ticksPerSecondPerStock = ticksPerSecondPerStock.clamp(1, 50),
        _random = random ?? math.Random(),
        _now = now ?? DateTime.now {
    final DateTime initialTime = _now();
    for (final StockMetadata stock in kMarketStocks) {
      _symbols.add(stock.symbol);
      _quotes[stock.symbol] = StockQuote(
        symbol: stock.symbol,
        companyName: stock.companyName,
        ltpPaise: stock.initialPricePaise,
        previousClosePaise: stock.initialPricePaise,
        lastTickDirection: PriceDirection.unchanged,
        tickSequence: 0,
        updatedAt: initialTime,
      );
    }
    _unmodifiableQuotes = Map<String, StockQuote>.unmodifiable(_quotes);
  }

  static const int kFrameIntervalMs = 20;
  static const int kMinTickRatePerStock = 1;
  static const int kMaxTickRatePerStock = 50;
  static const int kMaxWalkBps = 40;
  static const int kMinPricePaise = 100;

  final math.Random _random;
  final DateTime Function() _now;
  final List<String> _symbols = <String>[];
  final Map<String, StockQuote> _quotes = <String, StockQuote>{};
  late Map<String, StockQuote> _unmodifiableQuotes;

  final StreamController<MarketTick> _tickController =
      StreamController<MarketTick>.broadcast();
  final StreamController<Map<String, StockQuote>> _quotesController =
      StreamController<Map<String, StockQuote>>.broadcast();

  int _ticksPerSecondPerStock;
  int _roundRobinIndex = 0;
  Timer? _timer;
  bool _isDisposed = false;

  Map<String, StockQuote> get currentQuotes => _unmodifiableQuotes;

  StockQuote? getQuote(String symbol) => _quotes[symbol];

  int get ticksPerSecondPerStock => _ticksPerSecondPerStock;

  bool get isRunning => _timer != null && !_isDisposed;

  Stream<MarketTick> get tickStream => _tickController.stream;

  Stream<Map<String, StockQuote>> get quotesStream => _quotesController.stream;

  void start() {
    if (_isDisposed || _timer != null) {
      return;
    }
    _startTimer();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void setTickRate(int ticksPerSecondPerStock) {
    final int clamped = ticksPerSecondPerStock.clamp(
      kMinTickRatePerStock,
      kMaxTickRatePerStock,
    );
    if (clamped == _ticksPerSecondPerStock) {
      return;
    }
    _ticksPerSecondPerStock = clamped;
    if (_timer != null && !_isDisposed) {
      stop();
      _startTimer();
    }
  }

  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    stop();
    _tickController.close();
    _quotesController.close();
  }

  @visibleForTesting
  void emitTickForTest(String symbol, int newLtpPaise) {
    if (_isDisposed) {
      return;
    }
    if (!_quotes.containsKey(symbol)) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    _applyTick(symbol, newLtpPaise);
  }

  void _startTimer() {
    final int stockCount = _symbols.length;
    if (stockCount == 0) {
      return;
    }
    final int stocksPerTick = math.max(
      1,
      (stockCount * _ticksPerSecondPerStock + 49) ~/ 50,
    );
    final int totalTicksPerSec = stockCount * _ticksPerSecondPerStock;
    final int intervalMs = math.max(
      kFrameIntervalMs,
      (1000 * stocksPerTick) ~/ totalTicksPerSec,
    );

    _timer = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (_) => _onTimerTick(stocksPerTick),
    );
  }

  void _onTimerTick(int stocksPerTick) {
    if (_isDisposed || _symbols.isEmpty) {
      return;
    }
    for (int i = 0; i < stocksPerTick; i++) {
      final String symbol = _symbols[_roundRobinIndex];
      _roundRobinIndex = (_roundRobinIndex + 1) % _symbols.length;
      final StockQuote oldQuote = _quotes[symbol]!;
      final int nextLtpPaise = _computeNextPrice(oldQuote);
      _applyTick(symbol, nextLtpPaise);
    }
  }

  int _computeNextPrice(StockQuote oldQuote) {
    final int magnitudeBps = _random.nextInt(kMaxWalkBps) + 1;
    final int sign = _random.nextBool() ? 1 : -1;
    final int stepPaise = math.max(
      1,
      (oldQuote.ltpPaise * magnitudeBps) ~/ 10000,
    );

    final int minPrice = math.max(
      kMinPricePaise,
      (oldQuote.previousClosePaise + 1) ~/ 2,
    );
    final int maxPrice = math.max(
      minPrice,
      oldQuote.previousClosePaise * 2,
    );

    int candidate = (oldQuote.ltpPaise + (sign * stepPaise)).clamp(
      minPrice,
      maxPrice,
    );
    if (candidate == oldQuote.ltpPaise && minPrice < maxPrice) {
      candidate = (oldQuote.ltpPaise - (sign * stepPaise)).clamp(
        minPrice,
        maxPrice,
      );
    }
    return candidate;
  }

  void _applyTick(String symbol, int newLtpPaise) {
    final StockQuote oldQuote = _quotes[symbol]!;
    final int delta = newLtpPaise - oldQuote.ltpPaise;
    final PriceDirection direction;
    final int nextSequence;
    if (delta > 0) {
      direction = PriceDirection.up;
      nextSequence = oldQuote.tickSequence + 1;
    } else if (delta < 0) {
      direction = PriceDirection.down;
      nextSequence = oldQuote.tickSequence + 1;
    } else {
      direction = PriceDirection.unchanged;
      nextSequence = oldQuote.tickSequence;
    }

    final DateTime timestamp = _now();
    final StockQuote updatedQuote = oldQuote.copyWith(
      ltpPaise: newLtpPaise,
      lastTickDirection: direction,
      tickSequence: nextSequence,
      updatedAt: timestamp,
    );

    _quotes[symbol] = updatedQuote;
    _unmodifiableQuotes = Map<String, StockQuote>.unmodifiable(_quotes);

    if (!_tickController.isClosed) {
      _tickController.add(
        MarketTick(
          symbol: symbol,
          ltpPaise: newLtpPaise,
          previousClosePaise: oldQuote.previousClosePaise,
          direction: direction,
          timestamp: timestamp,
        ),
      );
    }
    if (!_quotesController.isClosed) {
      _quotesController.add(_unmodifiableQuotes);
    }
  }
}
