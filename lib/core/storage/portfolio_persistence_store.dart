import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/key_value_store.dart';

const String kPortfolioSnapshotKey = 'portfolio_snapshot_v1';

class PersistedHolding extends Equatable {
  const PersistedHolding({
    required this.symbol,
    required this.quantity,
    required this.totalCostPaise,
  });

  factory PersistedHolding.fromJson(Map<String, dynamic> json) {
    final Object? rawSymbol = json['symbol'];
    final Object? rawQuantity = json['quantity'];
    final Object? rawTotalCost = json['totalCostPaise'];

    if (rawSymbol is! String || !kMarketStockBySymbol.containsKey(rawSymbol)) {
      throw const FormatException('Invalid holding symbol');
    }
    if (rawQuantity is! int || rawQuantity <= 0) {
      throw const FormatException('Invalid holding quantity');
    }
    if (rawTotalCost is! int || rawTotalCost < 0) {
      throw const FormatException('Invalid holding totalCostPaise');
    }

    return PersistedHolding(
      symbol: rawSymbol,
      quantity: rawQuantity,
      totalCostPaise: rawTotalCost,
    );
  }

  final String symbol;
  final int quantity;
  final int totalCostPaise;

  PersistedHolding copyWith({
    String? symbol,
    int? quantity,
    int? totalCostPaise,
  }) {
    return PersistedHolding(
      symbol: symbol ?? this.symbol,
      quantity: quantity ?? this.quantity,
      totalCostPaise: totalCostPaise ?? this.totalCostPaise,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'symbol': symbol,
        'quantity': quantity,
        'totalCostPaise': totalCostPaise,
      };

  @override
  List<Object?> get props => <Object?>[symbol, quantity, totalCostPaise];
}

class PersistedOrder extends Equatable {
  const PersistedOrder({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPricePaise,
    required this.totalValuePaise,
    required this.walletBalanceAfterPaise,
    required this.createdAt,
  });

  factory PersistedOrder.fromJson(Map<String, dynamic> json) {
    final Object? rawId = json['id'];
    final Object? rawSymbol = json['symbol'];
    final Object? rawSide = json['side'];
    final Object? rawQuantity = json['quantity'];
    final Object? rawExecutionPrice = json['executionPricePaise'];
    final Object? rawTotalValue = json['totalValuePaise'];
    final Object? rawWalletAfter = json['walletBalanceAfterPaise'];
    final Object? rawCreatedAt = json['createdAt'];

    if (rawId is! String || rawId.isEmpty) {
      throw const FormatException('Invalid order id');
    }
    if (rawSymbol is! String || !kMarketStockBySymbol.containsKey(rawSymbol)) {
      throw const FormatException('Invalid order symbol');
    }
    if (rawSide is! String || (rawSide != 'buy' && rawSide != 'sell')) {
      throw const FormatException('Invalid order side');
    }
    if (rawQuantity is! int || rawQuantity <= 0) {
      throw const FormatException('Invalid order quantity');
    }
    if (rawExecutionPrice is! int || rawExecutionPrice <= 0) {
      throw const FormatException('Invalid order executionPricePaise');
    }
    if (rawTotalValue is! int || rawTotalValue < 0) {
      throw const FormatException('Invalid order totalValuePaise');
    }
    if (rawWalletAfter is! int || rawWalletAfter < 0) {
      throw const FormatException('Invalid order walletBalanceAfterPaise');
    }
    if (rawCreatedAt is! String) {
      throw const FormatException('Invalid order createdAt');
    }
    final DateTime? parsedCreatedAt = DateTime.tryParse(rawCreatedAt);
    if (parsedCreatedAt == null) {
      throw const FormatException('Malformed order createdAt timestamp');
    }

    return PersistedOrder(
      id: rawId,
      symbol: rawSymbol,
      side: rawSide,
      quantity: rawQuantity,
      executionPricePaise: rawExecutionPrice,
      totalValuePaise: rawTotalValue,
      walletBalanceAfterPaise: rawWalletAfter,
      createdAt: parsedCreatedAt,
    );
  }

  final String id;
  final String symbol;
  final String side;
  final int quantity;
  final int executionPricePaise;
  final int totalValuePaise;
  final int walletBalanceAfterPaise;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'symbol': symbol,
        'side': side,
        'quantity': quantity,
        'executionPricePaise': executionPricePaise,
        'totalValuePaise': totalValuePaise,
        'walletBalanceAfterPaise': walletBalanceAfterPaise,
        'createdAt': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => <Object?>[
        id,
        symbol,
        side,
        quantity,
        executionPricePaise,
        totalValuePaise,
        walletBalanceAfterPaise,
        createdAt,
      ];
}

class PortfolioSnapshot extends Equatable {
  const PortfolioSnapshot({
    required this.walletBalancePaise,
    this.holdings = const <PersistedHolding>[],
    this.orders = const <PersistedOrder>[],
  });

  const PortfolioSnapshot.initial()
      : walletBalancePaise = kInitialWalletBalancePaise,
        holdings = const <PersistedHolding>[],
        orders = const <PersistedOrder>[];

  factory PortfolioSnapshot.fromJson(Map<String, dynamic> json) {
    final Object? rawWallet = json['walletBalancePaise'];
    if (rawWallet is! int || rawWallet < 0) {
      throw const FormatException('Invalid walletBalancePaise');
    }

    final List<PersistedHolding> parsedHoldings = <PersistedHolding>[];
    final Set<String> seenSymbols = <String>{};
    final Object? rawHoldings = json['holdings'];
    if (rawHoldings != null) {
      if (rawHoldings is! List<dynamic>) {
        throw const FormatException('Invalid holdings list');
      }
      for (final dynamic entry in rawHoldings) {
        if (entry is! Map) {
          continue;
        }
        try {
          final PersistedHolding holding = PersistedHolding.fromJson(
            Map<String, dynamic>.from(entry),
          );
          if (seenSymbols.add(holding.symbol)) {
            parsedHoldings.add(holding);
          }
        } on FormatException {
          // Skip invalid or unknown-symbol holding row during recovery.
        }
      }
    }

    final List<PersistedOrder> parsedOrders = <PersistedOrder>[];
    final Object? rawOrders = json['orders'];
    if (rawOrders != null) {
      if (rawOrders is! List<dynamic>) {
        throw const FormatException('Invalid orders list');
      }
      for (final dynamic entry in rawOrders) {
        if (entry is! Map) {
          continue;
        }
        try {
          parsedOrders.add(
            PersistedOrder.fromJson(Map<String, dynamic>.from(entry)),
          );
        } on FormatException {
          // Skip invalid or unknown-symbol order row during recovery.
        }
      }
    }

    return PortfolioSnapshot(
      walletBalancePaise: rawWallet,
      holdings: List<PersistedHolding>.unmodifiable(parsedHoldings),
      orders: List<PersistedOrder>.unmodifiable(parsedOrders),
    );
  }

  final int walletBalancePaise;
  final List<PersistedHolding> holdings;
  final List<PersistedOrder> orders;

  PortfolioSnapshot copyWith({
    int? walletBalancePaise,
    List<PersistedHolding>? holdings,
    List<PersistedOrder>? orders,
  }) {
    return PortfolioSnapshot(
      walletBalancePaise: walletBalancePaise ?? this.walletBalancePaise,
      holdings: holdings ?? this.holdings,
      orders: orders ?? this.orders,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'walletBalancePaise': walletBalancePaise,
        'holdings': holdings.map((PersistedHolding h) => h.toJson()).toList(),
        'orders': orders.map((PersistedOrder o) => o.toJson()).toList(),
      };

  @override
  List<Object?> get props => <Object?>[walletBalancePaise, holdings, orders];
}

class PortfolioPersistenceStore {
  PortfolioPersistenceStore(this._store);

  final KeyValueStore _store;
  final StreamController<PortfolioSnapshot> _snapshotController =
      StreamController<PortfolioSnapshot>.broadcast();

  Future<void> _pendingChain = Future<void>.value();
  PortfolioSnapshot? _cached;

  Future<PortfolioSnapshot> load() => _enqueue(_loadUnlocked);

  Stream<PortfolioSnapshot> watchSnapshot() => _snapshotController.stream;

  Future<T> runTransaction<T>(
    ({PortfolioSnapshot next, T result}) Function(PortfolioSnapshot current)
        mutator,
  ) {
    return _enqueue(() async {
      final PortfolioSnapshot current = await _loadUnlocked();
      final ({PortfolioSnapshot next, T result}) outcome = mutator(current);
      final String encoded = jsonEncode(outcome.next.toJson());
      final bool persisted =
          await _store.setString(kPortfolioSnapshotKey, encoded);
      if (!persisted) {
        throw StateError('Failed to persist portfolio snapshot');
      }
      _cached = outcome.next;
      if (!_snapshotController.isClosed) {
        _snapshotController.add(outcome.next);
      }
      return outcome.result;
    });
  }

  void dispose() {
    unawaited(_snapshotController.close());
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final Completer<T> completer = Completer<T>();
    _pendingChain = _pendingChain.then((_) async {
      try {
        final T result = await action();
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });
    return completer.future;
  }

  Future<PortfolioSnapshot> _loadUnlocked() async {
    final PortfolioSnapshot? cached = _cached;
    if (cached != null) {
      return cached;
    }
    final PortfolioSnapshot loaded = _readFromStore();
    _cached = loaded;
    return loaded;
  }

  PortfolioSnapshot _readFromStore() {
    try {
      final String? raw = _store.getString(kPortfolioSnapshotKey);
      if (raw == null || raw.trim().isEmpty) {
        return const PortfolioSnapshot.initial();
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const PortfolioSnapshot.initial();
      }
      return PortfolioSnapshot.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const PortfolioSnapshot.initial();
    }
  }
}
