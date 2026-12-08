import 'package:equatable/equatable.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

class MarketState extends Equatable {
  const MarketState({
    required this.quotes,
    required this.ticksPerSecondPerStock,
    required this.isStreaming,
  });

  final Map<String, StockQuote> quotes;
  final int ticksPerSecondPerStock;
  final bool isStreaming;

  StockQuote? quoteFor(String symbol) => quotes[symbol];

  MarketState copyWith({
    Map<String, StockQuote>? quotes,
    int? ticksPerSecondPerStock,
    bool? isStreaming,
  }) {
    return MarketState(
      quotes: quotes ?? this.quotes,
      ticksPerSecondPerStock:
          ticksPerSecondPerStock ?? this.ticksPerSecondPerStock,
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        quotes,
        ticksPerSecondPerStock,
        isStreaming,
      ];
}
