import 'package:equatable/equatable.dart';
import 'package:trading_app/core/constants/market_stocks.dart';

class Watchlist extends Equatable {
  const Watchlist({
    required this.id,
    required this.name,
    required this.symbols,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final Object? rawId = json['id'];
    final Object? rawName = json['name'];
    final Object? rawSymbols = json['symbols'];
    final Object? rawCreatedAt = json['createdAt'];
    final Object? rawUpdatedAt = json['updatedAt'];

    if (rawId is! String || rawId.trim().isEmpty) {
      throw const FormatException('Invalid watchlist id');
    }
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const FormatException('Invalid watchlist name');
    }
    if (rawCreatedAt is! String) {
      throw const FormatException('Invalid watchlist createdAt');
    }
    if (rawUpdatedAt is! String) {
      throw const FormatException('Invalid watchlist updatedAt');
    }

    final DateTime? parsedCreatedAt = DateTime.tryParse(rawCreatedAt);
    final DateTime? parsedUpdatedAt = DateTime.tryParse(rawUpdatedAt);
    if (parsedCreatedAt == null || parsedUpdatedAt == null) {
      throw const FormatException('Malformed watchlist timestamp');
    }

    final List<String> sanitizedSymbols = <String>[];
    final Set<String> seenSymbols = <String>{};
    if (rawSymbols != null) {
      if (rawSymbols is! List<dynamic>) {
        throw const FormatException('Invalid watchlist symbols');
      }
      for (final dynamic entry in rawSymbols) {
        if (entry is String &&
            kMarketStockBySymbol.containsKey(entry) &&
            seenSymbols.add(entry)) {
          sanitizedSymbols.add(entry);
        }
      }
    }

    return Watchlist(
      id: rawId,
      name: rawName.trim(),
      symbols: List<String>.unmodifiable(sanitizedSymbols),
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
    );
  }

  final String id;
  final String name;
  final List<String> symbols;
  final DateTime createdAt;
  final DateTime updatedAt;

  static List<String> sanitizeSymbols(Iterable<String> rawSymbols) {
    final List<String> sanitized = <String>[];
    final Set<String> seen = <String>{};
    for (final String symbol in rawSymbols) {
      if (kMarketStockBySymbol.containsKey(symbol) && seen.add(symbol)) {
        sanitized.add(symbol);
      }
    }
    return List<String>.unmodifiable(sanitized);
  }

  Watchlist copyWith({
    String? id,
    String? name,
    List<String>? symbols,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Watchlist(
      id: id ?? this.id,
      name: name ?? this.name,
      symbols: symbols != null
          ? List<String>.unmodifiable(symbols)
          : this.symbols,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'symbols': List<String>.of(symbols),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        symbols,
        createdAt,
        updatedAt,
      ];
}
