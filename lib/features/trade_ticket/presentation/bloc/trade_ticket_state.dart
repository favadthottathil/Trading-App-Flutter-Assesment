import 'package:equatable/equatable.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';

enum TradeTicketStatus {
  initial,
  ready,
  submitting,
  failure,
}

class TradeTicketState extends Equatable {
  const TradeTicketState({
    this.status = TradeTicketStatus.initial,
    this.selectedSymbol = 'RELIANCE',
    this.side = OrderSide.buy,
    this.rawQuantity = '',
    this.parsedQuantity,
    this.liveLtpPaise = 0,
    this.projectedOrderValuePaise = 0,
    this.walletBalancePaise = kInitialWalletBalancePaise,
    this.heldQuantityForSelectedSymbol = 0,
    this.inlineError,
    this.canSubmit = false,
    this.isSubmitting = false,
    this.lastExecutedOrder,
    this.recentOrders = const <Order>[],
  });

  static const Object _unset = Object();

  final TradeTicketStatus status;
  final String selectedSymbol;
  final OrderSide side;
  final String rawQuantity;
  final int? parsedQuantity;
  final int liveLtpPaise;
  final int projectedOrderValuePaise;
  final int walletBalancePaise;
  final int heldQuantityForSelectedSymbol;
  final String? inlineError;
  final bool canSubmit;
  final bool isSubmitting;
  final Order? lastExecutedOrder;
  final List<Order> recentOrders;

  TradeTicketState copyWith({
    TradeTicketStatus? status,
    String? selectedSymbol,
    OrderSide? side,
    String? rawQuantity,
    Object? parsedQuantity = _unset,
    int? liveLtpPaise,
    int? projectedOrderValuePaise,
    int? walletBalancePaise,
    int? heldQuantityForSelectedSymbol,
    Object? inlineError = _unset,
    bool? canSubmit,
    bool? isSubmitting,
    Object? lastExecutedOrder = _unset,
    List<Order>? recentOrders,
  }) {
    return TradeTicketState(
      status: status ?? this.status,
      selectedSymbol: selectedSymbol ?? this.selectedSymbol,
      side: side ?? this.side,
      rawQuantity: rawQuantity ?? this.rawQuantity,
      parsedQuantity: identical(parsedQuantity, _unset)
          ? this.parsedQuantity
          : parsedQuantity as int?,
      liveLtpPaise: liveLtpPaise ?? this.liveLtpPaise,
      projectedOrderValuePaise:
          projectedOrderValuePaise ?? this.projectedOrderValuePaise,
      walletBalancePaise: walletBalancePaise ?? this.walletBalancePaise,
      heldQuantityForSelectedSymbol:
          heldQuantityForSelectedSymbol ?? this.heldQuantityForSelectedSymbol,
      inlineError: identical(inlineError, _unset)
          ? this.inlineError
          : inlineError as String?,
      canSubmit: canSubmit ?? this.canSubmit,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      lastExecutedOrder: identical(lastExecutedOrder, _unset)
          ? this.lastExecutedOrder
          : lastExecutedOrder as Order?,
      recentOrders: recentOrders ?? this.recentOrders,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        selectedSymbol,
        side,
        rawQuantity,
        parsedQuantity,
        liveLtpPaise,
        projectedOrderValuePaise,
        walletBalancePaise,
        heldQuantityForSelectedSymbol,
        inlineError,
        canSubmit,
        isSubmitting,
        lastExecutedOrder,
        recentOrders,
      ];
}
