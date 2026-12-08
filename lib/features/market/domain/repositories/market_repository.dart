import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

abstract interface class MarketRepository {
  Map<String, StockQuote> get currentQuotes;
  StockQuote? getQuote(String symbol);
  int get ticksPerSecondPerStock;
  Stream<MarketTick> get tickStream;
  Stream<Map<String, StockQuote>> get quotesStream;
  void start();
  void stop();
  void setTickRate(int ticksPerSecondPerStock);
  void dispose();
}
