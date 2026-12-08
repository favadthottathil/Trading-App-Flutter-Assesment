import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/domain/repositories/holdings_repository.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/wallet.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/order_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/repositories/wallet_repository.dart';
import 'package:trading_app/features/trade_ticket/domain/usecases/execute_trade_order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_event.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_state.dart';

class TradeTicketBloc extends Bloc<TradeTicketEvent, TradeTicketState> {
  TradeTicketBloc({
    required ExecuteTradeOrderUseCase executeTradeOrder,
    required WalletRepository walletRepository,
    required HoldingsRepository holdingsRepository,
    required OrderRepository orderRepository,
    required MarketRepository marketRepository,
  })  : _executeTradeOrder = executeTradeOrder,
        _walletRepository = walletRepository,
        _holdingsRepository = holdingsRepository,
        _orderRepository = orderRepository,
        _marketRepository = marketRepository,
        super(
          TradeTicketState(
            selectedSymbol: kMarketStocks.first.symbol,
            liveLtpPaise:
                marketRepository.getQuote(kMarketStocks.first.symbol)?.ltpPaise ??
                    kMarketStocks.first.initialPricePaise,
          ),
        ) {
    on<TradeTicketEvent>(
      _onEvent,
      transformer: sequential<TradeTicketEvent>(),
    );
  }

  static final BigInt _maxSignedInt64 = BigInt.parse('9223372036854775807');

  final ExecuteTradeOrderUseCase _executeTradeOrder;
  final WalletRepository _walletRepository;
  final HoldingsRepository _holdingsRepository;
  final OrderRepository _orderRepository;
  final MarketRepository _marketRepository;

  StreamSubscription<Wallet>? _walletSubscription;
  StreamSubscription<List<Holding>>? _holdingsSubscription;
  StreamSubscription<List<Order>>? _ordersSubscription;
  StreamSubscription<Map<String, StockQuote>>? _quotesSubscription;

  int _walletBalancePaise = kInitialWalletBalancePaise;
  List<Holding> _latestHoldings = const <Holding>[];
  List<Order> _latestOrders = const <Order>[];
  Map<String, StockQuote> _latestQuotes = const <String, StockQuote>{};
  bool _submissionInFlight = false;

  Future<void> _onEvent(
    TradeTicketEvent event,
    Emitter<TradeTicketState> emit,
  ) async {
    switch (event) {
      case TradeTicketStarted():
        await _onStarted(emit);
      case TradeTicketPreFilled():
        _onPreFilled(event, emit);
      case TradeTicketSymbolChanged():
        _onSymbolChanged(event, emit);
      case TradeTicketSideChanged():
        _onSideChanged(event, emit);
      case TradeTicketQuantityChanged():
        _onQuantityChanged(event, emit);
      case TradeTicketSubmitted():
        await _onSubmitted(emit);
      case TradeTicketResetAfterSubmission():
        _onResetAfterSubmission(emit);
      case TradeTicketPortfolioUpdated():
        _onPortfolioUpdated(event, emit);
      case TradeTicketQuotesUpdated():
        _onQuotesUpdated(event, emit);
    }
  }

  Future<void> _onStarted(Emitter<TradeTicketState> emit) async {
    await _walletSubscription?.cancel();
    await _holdingsSubscription?.cancel();
    await _ordersSubscription?.cancel();
    await _quotesSubscription?.cancel();

    _walletSubscription = _walletRepository.watchWallet().listen(
      (Wallet wallet) {
        if (!isClosed) {
          add(TradeTicketPortfolioUpdated(wallet: wallet));
        }
      },
    );

    _holdingsSubscription = _holdingsRepository.watchHoldings().listen(
      (List<Holding> holdings) {
        if (!isClosed) {
          add(TradeTicketPortfolioUpdated(holdings: holdings));
        }
      },
    );

    _ordersSubscription = _orderRepository.watchOrders().listen(
      (List<Order> orders) {
        if (!isClosed) {
          add(TradeTicketPortfolioUpdated(orders: orders));
        }
      },
    );

    _quotesSubscription = _marketRepository.quotesStream.listen(
      (Map<String, StockQuote> quotes) {
        if (!isClosed) {
          add(TradeTicketQuotesUpdated(quotes));
        }
      },
    );

    _latestQuotes = Map<String, StockQuote>.of(_marketRepository.currentQuotes);

    final (Wallet wallet, List<Holding> holdings, List<Order> orders) = await (
      _walletRepository.loadWallet(),
      _holdingsRepository.loadHoldings(),
      _orderRepository.loadOrders(),
    ).wait;

    _walletBalancePaise = wallet.balancePaise;
    _latestHoldings = List<Holding>.unmodifiable(holdings);
    _latestOrders = List<Order>.unmodifiable(orders);

    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
    );
  }

  void _onPreFilled(
    TradeTicketPreFilled event,
    Emitter<TradeTicketState> emit,
  ) {
    final String nextSymbol = kMarketStockBySymbol.containsKey(event.symbol)
        ? event.symbol
        : state.selectedSymbol;
    final OrderSide nextSide = event.side ?? OrderSide.buy;

    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
      selectedSymbol: nextSymbol,
      side: nextSide,
      rawQuantity: '',
      clearLastExecutedOrder: true,
    );
  }

  void _onSymbolChanged(
    TradeTicketSymbolChanged event,
    Emitter<TradeTicketState> emit,
  ) {
    if (!kMarketStockBySymbol.containsKey(event.symbol)) {
      return;
    }
    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
      selectedSymbol: event.symbol,
      clearLastExecutedOrder: true,
    );
  }

  void _onSideChanged(
    TradeTicketSideChanged event,
    Emitter<TradeTicketState> emit,
  ) {
    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
      side: event.side,
      clearLastExecutedOrder: true,
    );
  }

  void _onQuantityChanged(
    TradeTicketQuantityChanged event,
    Emitter<TradeTicketState> emit,
  ) {
    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
      rawQuantity: event.rawQuantity,
      clearLastExecutedOrder: true,
    );
  }

  Future<void> _onSubmitted(Emitter<TradeTicketState> emit) async {
    if (state.isSubmitting || _submissionInFlight) {
      return;
    }

    if (state.lastExecutedOrder != null && state.rawQuantity.trim().isEmpty) {
      return;
    }

    final QuantityParseResult parsed =
        DecimalMath.parseQuantity(state.rawQuantity);
    if (!parsed.isValid) {
      _recomputeAndEmit(
        emit,
        status: TradeTicketStatus.ready,
        showEmptyError: true,
      );
      return;
    }

    if (!state.canSubmit) {
      _recomputeAndEmit(emit);
      return;
    }

    _submissionInFlight = true;
    emit(
      state.copyWith(
        status: TradeTicketStatus.submitting,
        isSubmitting: true,
        inlineError: null,
        lastExecutedOrder: null,
      ),
    );

    try {
      final ExecuteTradeResult result = await _executeTradeOrder(
        symbol: state.selectedSymbol,
        side: state.side,
        rawQuantity: state.rawQuantity,
      );

      _latestQuotes = Map<String, StockQuote>.of(
        _marketRepository.currentQuotes,
      );

      switch (result) {
        case ExecuteTradeSuccess(:final Order order):
          _walletBalancePaise = order.walletBalanceAfterPaise;
          _recomputeAndEmit(
            emit,
            status: TradeTicketStatus.ready,
            rawQuantity: '',
            isSubmitting: false,
            lastExecutedOrder: order,
          );
        case ExecuteTradeFailure(:final String errorMessage):
          _recomputeAndEmit(
            emit,
            status: TradeTicketStatus.failure,
            isSubmitting: false,
            overrideInlineError: errorMessage,
            clearLastExecutedOrder: true,
          );
      }
    } finally {
      _submissionInFlight = false;
    }
  }

  void _onResetAfterSubmission(Emitter<TradeTicketState> emit) {
    _recomputeAndEmit(
      emit,
      status: TradeTicketStatus.ready,
      rawQuantity: '',
      isSubmitting: false,
      clearLastExecutedOrder: true,
    );
  }

  void _onPortfolioUpdated(
    TradeTicketPortfolioUpdated event,
    Emitter<TradeTicketState> emit,
  ) {
    if (event.wallet != null) {
      _walletBalancePaise = event.wallet!.balancePaise;
    }
    if (event.holdings != null) {
      _latestHoldings = List<Holding>.unmodifiable(event.holdings!);
    }
    if (event.orders != null) {
      _latestOrders = List<Order>.unmodifiable(event.orders!);
    }
    _recomputeAndEmit(
      emit,
      status: state.status == TradeTicketStatus.initial
          ? TradeTicketStatus.ready
          : state.status,
    );
  }

  void _onQuotesUpdated(
    TradeTicketQuotesUpdated event,
    Emitter<TradeTicketState> emit,
  ) {
    _latestQuotes = Map<String, StockQuote>.of(event.quotes);
    _recomputeAndEmit(emit);
  }

  void _recomputeAndEmit(
    Emitter<TradeTicketState> emit, {
    TradeTicketStatus? status,
    String? selectedSymbol,
    OrderSide? side,
    String? rawQuantity,
    bool? isSubmitting,
    Order? lastExecutedOrder,
    bool clearLastExecutedOrder = false,
    bool showEmptyError = false,
    String? overrideInlineError,
  }) {
    final String effectiveSymbol = selectedSymbol ?? state.selectedSymbol;
    final OrderSide effectiveSide = side ?? state.side;
    final String effectiveRawQty = rawQuantity ?? state.rawQuantity;

    final StockQuote? liveQuote = _latestQuotes[effectiveSymbol] ??
        _marketRepository.getQuote(effectiveSymbol);
    final int liveLtpPaise = liveQuote?.ltpPaise ??
        kMarketStockBySymbol[effectiveSymbol]?.initialPricePaise ??
        0;

    int heldQty = 0;
    for (final Holding holding in _latestHoldings) {
      if (holding.symbol == effectiveSymbol) {
        heldQty = holding.quantity;
        break;
      }
    }

    final QuantityParseResult parsed =
        DecimalMath.parseQuantity(effectiveRawQty);
    int? parsedQuantity;
    int projectedOrderValuePaise = 0;
    String? inlineError;
    bool canSubmit = false;

    if (!parsed.isValid) {
      switch (parsed.error!) {
        case QuantityValidationError.empty:
          inlineError =
              showEmptyError ? 'Enter a valid whole-number quantity' : null;
        case QuantityValidationError.nonInteger:
          inlineError = 'Enter a whole number quantity (no decimals)';
        case QuantityValidationError.zeroOrNegative:
          inlineError = 'Quantity must be greater than zero';
      }
    } else {
      parsedQuantity = parsed.quantity!;
      final BigInt bigProjected =
          BigInt.from(liveLtpPaise) * BigInt.from(parsedQuantity);
      final bool exceedsInt64 = bigProjected > _maxSignedInt64;
      projectedOrderValuePaise = exceedsInt64 ? 0 : bigProjected.toInt();

      if (liveLtpPaise <= 0) {
        inlineError = 'Live market quote unavailable';
        canSubmit = false;
      } else if (effectiveSide == OrderSide.buy) {
        if (exceedsInt64 || bigProjected > BigInt.from(_walletBalancePaise)) {
          inlineError = 'Insufficient wallet balance';
          canSubmit = false;
        } else {
          inlineError = null;
          canSubmit = true;
        }
      } else {
        if (parsedQuantity > heldQty) {
          inlineError = 'Insufficient held quantity (held: $heldQty)';
          canSubmit = false;
        } else if (exceedsInt64) {
          inlineError = 'Order value exceeds maximum supported amount';
          canSubmit = false;
        } else {
          inlineError = null;
          canSubmit = true;
        }
      }
    }

    if (overrideInlineError != null) {
      inlineError = overrideInlineError;
    }

    emit(
      state.copyWith(
        status: status ?? state.status,
        selectedSymbol: effectiveSymbol,
        side: effectiveSide,
        rawQuantity: effectiveRawQty,
        parsedQuantity: parsedQuantity,
        liveLtpPaise: liveLtpPaise,
        projectedOrderValuePaise: projectedOrderValuePaise,
        walletBalancePaise: _walletBalancePaise,
        heldQuantityForSelectedSymbol: heldQty,
        inlineError: inlineError,
        canSubmit: canSubmit,
        isSubmitting: isSubmitting ?? state.isSubmitting,
        lastExecutedOrder: clearLastExecutedOrder
            ? null
            : (lastExecutedOrder ?? state.lastExecutedOrder),
        recentOrders: _latestOrders,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _walletSubscription?.cancel();
    await _holdingsSubscription?.cancel();
    await _ordersSubscription?.cancel();
    await _quotesSubscription?.cancel();
    _walletSubscription = null;
    _holdingsSubscription = null;
    _ordersSubscription = null;
    _quotesSubscription = null;
    return super.close();
  }
}
