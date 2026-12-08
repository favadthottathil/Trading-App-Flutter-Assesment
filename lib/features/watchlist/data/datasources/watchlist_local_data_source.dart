import 'dart:convert';

import 'package:trading_app/core/storage/key_value_store.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';

const String kWatchlistsStorageKey = 'watchlists_v1';
const String kWatchlistInitializedKey = 'watchlist_initialized_v1';
const String kActiveWatchlistIdKey = 'active_watchlist_id_v1';

const String kDefaultWatchlistId = 'primary';
const String kDefaultWatchlistName = 'Primary';
const List<String> kDefaultWatchlistSymbols = <String>[
  'RELIANCE',
  'TCS',
  'INFY',
  'HDFCBANK',
  'ICICIBANK',
];

class WatchlistLocalDataSource {
  WatchlistLocalDataSource(
    this._store, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final KeyValueStore _store;
  final DateTime Function() _now;

  Future<List<Watchlist>> loadWatchlists() async {
    final bool isInitialized =
        _store.getString(kWatchlistInitializedKey) == 'true';

    if (!isInitialized) {
      final DateTime now = _now();
      final Watchlist primary = Watchlist(
        id: kDefaultWatchlistId,
        name: kDefaultWatchlistName,
        symbols: List<String>.unmodifiable(kDefaultWatchlistSymbols),
        createdAt: now,
        updatedAt: now,
      );
      final List<Watchlist> seeded = List<Watchlist>.unmodifiable(<Watchlist>[
        primary,
      ]);
      await saveWatchlists(seeded);
      await saveActiveWatchlistId(primary.id);
      await _store.setString(kWatchlistInitializedKey, 'true');
      return seeded;
    }

    final String? raw = _store.getString(kWatchlistsStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <Watchlist>[];
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return const <Watchlist>[];
      }

      final List<Watchlist> parsed = <Watchlist>[];
      final Set<String> seenIds = <String>{};
      for (final dynamic entry in decoded) {
        if (entry is! Map) {
          continue;
        }
        try {
          final Watchlist watchlist = Watchlist.fromJson(
            Map<String, dynamic>.from(entry),
          );
          if (seenIds.add(watchlist.id)) {
            parsed.add(watchlist);
          }
        } on FormatException {
          // Skip malformed watchlist entry during recovery.
        }
      }
      return List<Watchlist>.unmodifiable(parsed);
    } catch (_) {
      return const <Watchlist>[];
    }
  }

  Future<void> saveWatchlists(List<Watchlist> watchlists) async {
    final String encoded = jsonEncode(
      watchlists
          .map((Watchlist watchlist) => watchlist.toJson())
          .toList(growable: false),
    );
    await _store.setString(kWatchlistsStorageKey, encoded);
    await _store.setString(kWatchlistInitializedKey, 'true');
  }

  Future<String?> loadActiveWatchlistId() async {
    final String? id = _store.getString(kActiveWatchlistIdKey);
    if (id == null || id.trim().isEmpty) {
      return null;
    }
    return id;
  }

  Future<void> saveActiveWatchlistId(String? watchlistId) async {
    if (watchlistId == null || watchlistId.trim().isEmpty) {
      await _store.remove(kActiveWatchlistIdKey);
      return;
    }
    await _store.setString(kActiveWatchlistIdKey, watchlistId);
  }
}
