import 'package:equatable/equatable.dart';
import 'package:trading_app/features/holdings/domain/entities/holding.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_state.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

sealed class HoldingsEvent extends Equatable {
  const HoldingsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

final class HoldingsStarted extends HoldingsEvent {
  const HoldingsStarted();
}

final class HoldingsSortChanged extends HoldingsEvent {
  const HoldingsSortChanged(
    this.field, {
    this.direction,
  });

  final HoldingsSortField field;
  final SortDirection? direction;

  @override
  List<Object?> get props => <Object?>[field, direction];
}

final class HoldingsSnapshotUpdated extends HoldingsEvent {
  const HoldingsSnapshotUpdated(this.holdings);

  final List<Holding> holdings;

  @override
  List<Object?> get props => <Object?>[holdings];
}

final class HoldingsQuotesUpdated extends HoldingsEvent {
  const HoldingsQuotesUpdated(this.quotes);

  final Map<String, StockQuote> quotes;

  @override
  List<Object?> get props => <Object?>[quotes];
}
