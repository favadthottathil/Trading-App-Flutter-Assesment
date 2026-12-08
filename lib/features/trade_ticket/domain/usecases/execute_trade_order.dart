import 'package:equatable/equatable.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/storage/portfolio_persistence_store.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';

sealed class ExecuteTradeResult extends Equatable {
  const ExecuteTradeResult();

  bool get isSuccess;
  Order? get order;
  String? get errorMessage;
  bool get isValidationFailure;
}

final class ExecuteTradeSuccess extends ExecuteTradeResult {
  const ExecuteTradeSuccess(this.order);

  @override
  final Order order;

  @override
  bool get isSuccess => true;

  @override
  String? get errorMessage => null;

  @override
  bool get isValidationFailure => false;

  @override
  List<Object?> get props => <Object?>[order];
}

final class ExecuteTradeFailure extends ExecuteTradeResult {
  const ExecuteTradeFailure({
    required String message,
    this.isValidationFailure = true,
  }) : errorMessage = message;

  @override
  final String errorMessage;

  @override
  final bool isValidationFailure;

  @override
  bool get isSuccess => false;

  @override
  Order? get order => null;

  @override
  List<Object?> get props => <Object?>[errorMessage, isValidationFailure];
}

class _TradeValidationException implements Exception {
  const _TradeValidationException(this.message);

  final String message;
}

class ExecuteTradeOrderUseCase {
  ExecuteTradeOrderUseCase({
    required PortfolioPersistenceStore portfolioStore,
    required MarketRepository marketRepository,
    DateTime Function()? now,
    String Function()? idGenerator,
  })  : _portfolioStore = portfolioStore,
        _marketRepository = marketRepository,
        _now = now ?? DateTime.now,
        _idGenerator = idGenerator;

  static final BigInt _maxSignedInt64 = BigInt.parse('9223372036854775807');

  final PortfolioPersistenceStore _portfolioStore;
  final MarketRepository _marketRepository;
  final DateTime Function() _now;
  final String Function()? _idGenerator;
  int _idSequence = 0;

  Future<ExecuteTradeResult> call({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
  }) async {
    if (!kMarketStockBySymbol.containsKey(symbol)) {
      return ExecuteTradeFailure(
        message: 'Unknown stock symbol: $symbol',
        isValidationFailure: true,
      );
    }

    final QuantityParseResult parsed = DecimalMath.parseQuantity(rawQuantity);
    if (!parsed.isValid) {
      return ExecuteTradeFailure(
        message: _validationMessageForError(parsed.error!),
        isValidationFailure: true,
      );
    }

    final int quantity = parsed.quantity!;

    try {
      final Order executedOrder =
          await _portfolioStore.runTransaction<Order>(
        (PortfolioSnapshot current) {
          final StockQuote? quote = _marketRepository.getQuote(symbol);
          if (quote == null || quote.ltpPaise <= 0) {
            throw _TradeValidationException(
              'Live market quote unavailable for $symbol',
            );
          }

          final int submitLtpPaise = quote.ltpPaise;
          final BigInt bigTotalValue =
              BigInt.from(submitLtpPaise) * BigInt.from(quantity);

          if (side == OrderSide.buy) {
            if (bigTotalValue > BigInt.from(current.walletBalancePaise)) {
              throw const _TradeValidationException(
                'Insufficient wallet balance',
              );
            }
          }

          if (bigTotalValue > _maxSignedInt64) {
            throw const _TradeValidationException(
              'Order value exceeds maximum supported amount',
            );
          }

          final int totalValuePaise = bigTotalValue.toInt();
          final int nextWalletBalancePaise;
          final List<PersistedHolding> nextHoldings;

          if (side == OrderSide.buy) {
            nextWalletBalancePaise =
                current.walletBalancePaise - totalValuePaise;
            nextHoldings = HoldingsRepository.applyBuyToPersistedList(
              current.holdings,
              symbol: symbol,
              quantity: quantity,
              totalCostPaise: totalValuePaise,
            );
          } else {
            int heldQty = 0;
            for (final PersistedHolding holding in current.holdings) {
              if (holding.symbol == symbol) {
                heldQty = holding.quantity;
                break;
              }
            }
            if (quantity > heldQty) {
              throw _TradeValidationException(
                'Insufficient held quantity (held: $heldQty)',
              );
            }

            final BigInt bigNextWallet =
                BigInt.from(current.walletBalancePaise) + bigTotalValue;
            if (bigNextWallet > _maxSignedInt64) {
              throw const _TradeValidationException(
                'Order value exceeds maximum supported wallet balance',
              );
            }
            nextWalletBalancePaise = bigNextWallet.toInt();
            nextHoldings = HoldingsRepository.applySellToPersistedList(
              current.holdings,
              symbol: symbol,
              sellQuantity: quantity,
            );
          }

          final DateTime createdAt = _now();
          final String orderId = _generateOrderId(createdAt);
          final Order order = Order(
            id: orderId,
            symbol: symbol,
            side: side,
            quantity: quantity,
            executionPricePaise: submitLtpPaise,
            totalValuePaise: totalValuePaise,
            walletBalanceAfterPaise: nextWalletBalancePaise,
            createdAt: createdAt,
          );

          final List<PersistedOrder> nextOrders =
              List<PersistedOrder>.unmodifiable(<PersistedOrder>[
            order.toPersisted(),
            ...current.orders,
          ]);

          return (
            next: PortfolioSnapshot(
              walletBalancePaise: nextWalletBalancePaise,
              holdings: nextHoldings,
              orders: nextOrders,
            ),
            result: order,
          );
        },
      );

      return ExecuteTradeSuccess(executedOrder);
    } on _TradeValidationException catch (error) {
      return ExecuteTradeFailure(
        message: error.message,
        isValidationFailure: true,
      );
    } catch (_) {
      return const ExecuteTradeFailure(
        message: 'Failed to execute order. Please try again.',
        isValidationFailure: false,
      );
    }
  }

  String _generateOrderId(DateTime timestamp) {
    final String? custom = _idGenerator?.call();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    _idSequence++;
    return 'ORD-${timestamp.microsecondsSinceEpoch}-$_idSequence';
  }

  static String _validationMessageForError(QuantityValidationError error) {
    switch (error) {
      case QuantityValidationError.empty:
        return 'Enter a valid whole-number quantity';
      case QuantityValidationError.nonInteger:
        return 'Enter a whole number quantity (no decimals)';
      case QuantityValidationError.zeroOrNegative:
        return 'Quantity must be greater than zero';
    }
  }
}
