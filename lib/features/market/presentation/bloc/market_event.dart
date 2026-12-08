import 'package:equatable/equatable.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';

sealed class MarketEvent extends Equatable {
  const MarketEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

final class MarketStarted extends MarketEvent {
  const MarketStarted();
}

final class MarketStopped extends MarketEvent {
  const MarketStopped();
}

final class MarketTickRateChanged extends MarketEvent {
  const MarketTickRateChanged(this.ticksPerSecondPerStock);

  final int ticksPerSecondPerStock;

  @override
  List<Object?> get props => <Object?>[ticksPerSecondPerStock];
}

final class MarketTickReceived extends MarketEvent {
  const MarketTickReceived(this.tick);

  final MarketTick tick;

  @override
  List<Object?> get props => <Object?>[tick];
}
