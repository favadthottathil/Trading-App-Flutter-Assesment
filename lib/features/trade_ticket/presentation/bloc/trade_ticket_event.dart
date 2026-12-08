import 'package:equatable/equatable.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';

sealed class TradeTicketEvent extends Equatable {
  const TradeTicketEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

final class TradeTicketStarted extends TradeTicketEvent {
  const TradeTicketStarted();
}

final class TradeTicketPreFilled extends TradeTicketEvent {
  const TradeTicketPreFilled({
    required this.symbol,
    this.side,
  });

  final String symbol;
  final OrderSide? side;

  @override
  List<Object?> get props => <Object?>[symbol, side];
}

final class TradeTicketSymbolChanged extends TradeTicketEvent {
  const TradeTicketSymbolChanged(this.symbol);

  final String symbol;

  @override
  List<Object?> get props => <Object?>[symbol];
}

final class TradeTicketSideChanged extends TradeTicketEvent {
  const TradeTicketSideChanged(this.side);

  final OrderSide side;

  @override
  List<Object?> get props => <Object?>[side];
}

final class TradeTicketQuantityChanged extends TradeTicketEvent {
  const TradeTicketQuantityChanged(this.rawQuantity);

  final String rawQuantity;

  @override
  List<Object?> get props => <Object?>[rawQuantity];
}

final class TradeTicketSubmitted extends TradeTicketEvent {
  const TradeTicketSubmitted();
}

final class TradeTicketResetAfterSubmission extends TradeTicketEvent {
  const TradeTicketResetAfterSubmission();
}

final class TradeTicketPortfolioUpdated extends TradeTicketEvent {
  const TradeTicketPortfolioUpdated({
    this.wallet,
    this.holdings,
    this.orders,
  });

  final Wallet? wallet;
  final List<Holding>? holdings;
  final List<Order>? orders;

  @override
  List<Object?> get props => <Object?>[wallet, holdings, orders];
}

final class TradeTicketQuotesUpdated extends TradeTicketEvent {
  const TradeTicketQuotesUpdated(this.quotes);

  final Map<String, StockQuote> quotes;

  @override
  List<Object?> get props => <Object?>[quotes];
}
