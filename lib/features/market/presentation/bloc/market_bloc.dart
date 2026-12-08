import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';
import 'package:trading_app/features/market/domain/repositories/market_repository.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/bloc/market_state.dart';

class MarketBloc extends Bloc<MarketEvent, MarketState> {
  MarketBloc({required MarketRepository repository})
      : _repository = repository,
        super(
          MarketState(
            quotes: Map<String, StockQuote>.unmodifiable(
              repository.currentQuotes,
            ),
            ticksPerSecondPerStock: repository.ticksPerSecondPerStock,
            isStreaming: false,
          ),
        ) {
    on<MarketEvent>(
      _onEvent,
      transformer: sequential<MarketEvent>(),
    );
  }

  final MarketRepository _repository;
  StreamSubscription<MarketTick>? _tickSubscription;

  Future<void> _onEvent(
    MarketEvent event,
    Emitter<MarketState> emit,
  ) async {
    switch (event) {
      case MarketStarted():
        await _onStarted(event, emit);
      case MarketStopped():
        await _onStopped(event, emit);
      case MarketTickRateChanged():
        _onTickRateChanged(event, emit);
      case MarketTickReceived():
        _onTickReceived(event, emit);
    }
  }

  Future<void> _onStarted(
    MarketStarted event,
    Emitter<MarketState> emit,
  ) async {
    if (_tickSubscription != null) {
      await _tickSubscription!.cancel();
      _tickSubscription = null;
    }
    _tickSubscription = _repository.tickStream.listen((MarketTick tick) {
      if (!isClosed) {
        add(MarketTickReceived(tick));
      }
    });
    _repository.start();
    emit(
      state.copyWith(
        quotes: Map<String, StockQuote>.unmodifiable(_repository.currentQuotes),
        ticksPerSecondPerStock: _repository.ticksPerSecondPerStock,
        isStreaming: true,
      ),
    );
  }

  Future<void> _onStopped(
    MarketStopped event,
    Emitter<MarketState> emit,
  ) async {
    _repository.stop();
    if (_tickSubscription != null) {
      await _tickSubscription!.cancel();
      _tickSubscription = null;
    }
    emit(state.copyWith(isStreaming: false));
  }

  void _onTickRateChanged(
    MarketTickRateChanged event,
    Emitter<MarketState> emit,
  ) {
    final int clampedRate = event.ticksPerSecondPerStock.clamp(1, 50);
    _repository.setTickRate(clampedRate);
    emit(state.copyWith(ticksPerSecondPerStock: clampedRate));
  }

  void _onTickReceived(
    MarketTickReceived event,
    Emitter<MarketState> emit,
  ) {
    final MarketTick tick = event.tick;
    final StockQuote? existing = state.quotes[tick.symbol];
    final StockMetadata? metadata = kMarketStockBySymbol[tick.symbol];

    final PriceDirection direction = tick.direction;
    final int nextSequence;
    final String companyName;
    if (existing != null) {
      nextSequence = direction == PriceDirection.unchanged
          ? existing.tickSequence
          : existing.tickSequence + 1;
      companyName = existing.companyName;
    } else {
      nextSequence = direction == PriceDirection.unchanged ? 0 : 1;
      companyName = metadata?.companyName ?? tick.symbol;
    }

    final StockQuote updatedQuote = StockQuote(
      symbol: tick.symbol,
      companyName: companyName,
      ltpPaise: tick.ltpPaise,
      previousClosePaise: tick.previousClosePaise,
      lastTickDirection: direction,
      tickSequence: nextSequence,
      updatedAt: tick.timestamp,
    );

    final Map<String, StockQuote> nextQuotes =
        Map<String, StockQuote>.of(state.quotes);
    nextQuotes[tick.symbol] = updatedQuote;

    emit(
      state.copyWith(
        quotes: Map<String, StockQuote>.unmodifiable(nextQuotes),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _tickSubscription?.cancel();
    _tickSubscription = null;
    return super.close();
  }
}
