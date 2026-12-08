import 'package:meta/meta.dart';

const int kInitialWalletBalancePaise = 50000000;

@immutable
class StockMetadata {
  const StockMetadata({
    required this.symbol,
    required this.companyName,
    required this.initialPricePaise,
  });

  final String symbol;
  final String companyName;
  final int initialPricePaise;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StockMetadata &&
          runtimeType == other.runtimeType &&
          symbol == other.symbol &&
          companyName == other.companyName &&
          initialPricePaise == other.initialPricePaise;

  @override
  int get hashCode => Object.hash(symbol, companyName, initialPricePaise);

  @override
  String toString() =>
      'StockMetadata(symbol: $symbol, companyName: $companyName, initialPricePaise: $initialPricePaise)';
}

const List<StockMetadata> kMarketStocks = <StockMetadata>[
  StockMetadata(
    symbol: 'RELIANCE',
    companyName: 'Reliance Industries Ltd.',
    initialPricePaise: 294550,
  ),
  StockMetadata(
    symbol: 'TCS',
    companyName: 'Tata Consultancy Services Ltd.',
    initialPricePaise: 412875,
  ),
  StockMetadata(
    symbol: 'INFY',
    companyName: 'Infosys Ltd.',
    initialPricePaise: 184230,
  ),
  StockMetadata(
    symbol: 'HDFCBANK',
    companyName: 'HDFC Bank Ltd.',
    initialPricePaise: 168540,
  ),
  StockMetadata(
    symbol: 'ICICIBANK',
    companyName: 'ICICI Bank Ltd.',
    initialPricePaise: 127460,
  ),
  StockMetadata(
    symbol: 'SBIN',
    companyName: 'State Bank of India',
    initialPricePaise: 81290,
  ),
  StockMetadata(
    symbol: 'ITC',
    companyName: 'ITC Ltd.',
    initialPricePaise: 48625,
  ),
  StockMetadata(
    symbol: 'LT',
    companyName: 'Larsen & Toubro Ltd.',
    initialPricePaise: 359080,
  ),
  StockMetadata(
    symbol: 'BHARTIARTL',
    companyName: 'Bharti Airtel Ltd.',
    initialPricePaise: 162415,
  ),
  StockMetadata(
    symbol: 'AXISBANK',
    companyName: 'Axis Bank Ltd.',
    initialPricePaise: 115870,
  ),
];

final Map<String, StockMetadata> kMarketStockBySymbol =
    Map<String, StockMetadata>.unmodifiable(<String, StockMetadata>{
  for (final StockMetadata stock in kMarketStocks) stock.symbol: stock,
});
