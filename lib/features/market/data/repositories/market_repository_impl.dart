import 'package:trading_app/features/market/data/datasources/mock_market_data_feed.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';

class MarketRepositoryImpl implements MarketRepository {
  MarketRepositoryImpl({required MockMarketDataFeed feed}) : _feed = feed;

  final MockMarketDataFeed _feed;

  @override
  Map<String, StockQuote> get currentQuotes => _feed.currentQuotes;

  @override
  StockQuote? getQuote(String symbol) => _feed.getQuote(symbol);

  @override
  int get ticksPerSecondPerStock => _feed.ticksPerSecondPerStock;

  @override
  Stream<MarketTick> get tickStream => _feed.tickStream;

  @override
  Stream<Map<String, StockQuote>> get quotesStream => _feed.quotesStream;

  @override
  void start() => _feed.start();

  @override
  void stop() => _feed.stop();

  @override
  void setTickRate(int ticksPerSecondPerStock) =>
      _feed.setTickRate(ticksPerSecondPerStock);

  @override
  void dispose() => _feed.dispose();
}
