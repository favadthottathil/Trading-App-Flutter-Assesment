import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';

enum WatchlistStatus { initial, loading, loaded, failure }

class WatchlistState extends Equatable {
  const WatchlistState({
    this.status = WatchlistStatus.initial,
    this.watchlists = const <Watchlist>[],
    this.activeWatchlistId,
    this.errorMessage,
  });

  final WatchlistStatus status;
  final List<Watchlist> watchlists;
  final String? activeWatchlistId;
  final String? errorMessage;

  Watchlist? get activeWatchlist {
    if (watchlists.isEmpty) {
      return null;
    }
    if (activeWatchlistId != null) {
      final Watchlist? match = watchlists.firstWhereOrNull(
        (Watchlist w) => w.id == activeWatchlistId,
      );
      if (match != null) {
        return match;
      }
    }
    return watchlists.firstOrNull;
  }

  WatchlistState copyWith({
    WatchlistStatus? status,
    List<Watchlist>? watchlists,
    String? activeWatchlistId,
    bool clearActiveWatchlistId = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return WatchlistState(
      status: status ?? this.status,
      watchlists: watchlists != null
          ? List<Watchlist>.unmodifiable(watchlists)
          : this.watchlists,
      activeWatchlistId: clearActiveWatchlistId
          ? null
          : (activeWatchlistId ?? this.activeWatchlistId),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        watchlists,
        activeWatchlistId,
        errorMessage,
      ];
}
