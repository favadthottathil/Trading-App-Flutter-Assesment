import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/watchlist/domain/entities/watchlist.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_state.dart';
import 'package:trading_app/features/watchlist/presentation/widgets/stock_picker_sheet.dart';
import 'package:trading_app/features/watchlist/presentation/widgets/watchlist_dialogs.dart';
import 'package:trading_app/features/watchlist/presentation/widgets/watchlist_stock_row.dart';

enum _WatchlistMenuAction { rename, delete }

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({
    super.key,
    this.onStockTap,
  });

  final void Function(String symbol)? onStockTap;

  Future<void> _handleCreateWatchlist(BuildContext context) async {
    final WatchlistBloc bloc = context.read<WatchlistBloc>();
    final String? name = await showCreateWatchlistDialog(context);
    if (name != null && !bloc.isClosed) {
      bloc.add(WatchlistCreated(name));
    }
  }

  Future<void> _handleRenameWatchlist(
    BuildContext context,
    Watchlist watchlist,
  ) async {
    final WatchlistBloc bloc = context.read<WatchlistBloc>();
    final String? newName = await showRenameWatchlistDialog(
      context,
      initialName: watchlist.name,
    );
    if (newName != null && !bloc.isClosed) {
      bloc.add(
        WatchlistRenamed(
          watchlistId: watchlist.id,
          newName: newName,
        ),
      );
    }
  }

  Future<void> _handleDeleteWatchlist(
    BuildContext context,
    Watchlist watchlist,
  ) async {
    final WatchlistBloc bloc = context.read<WatchlistBloc>();
    final bool confirmed = await showDeleteWatchlistDialog(
      context,
      watchlistName: watchlist.name,
    );
    if (confirmed && !bloc.isClosed) {
      bloc.add(WatchlistDeleted(watchlist.id));
    }
  }

  Future<void> _handleOpenStockPicker(
    BuildContext context,
    Watchlist watchlist,
  ) async {
    final WatchlistBloc bloc = context.read<WatchlistBloc>();
    await showStockPickerSheet(
      context,
      existingSymbols: watchlist.symbols.toSet(),
      onStockSelected: (String symbol) {
        if (!bloc.isClosed) {
          bloc.add(
            WatchlistStockAdded(
              watchlistId: watchlist.id,
              symbol: symbol,
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WatchlistBloc, WatchlistState>(
      builder: (BuildContext context, WatchlistState state) {
        final Watchlist? activeWatchlist = state.activeWatchlist;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Watchlists'),
            actions: <Widget>[
              if (activeWatchlist != null)
                TextButton.icon(
                  key: const ValueKey<String>('add_stock_button'),
                  onPressed: () =>
                      _handleOpenStockPicker(context, activeWatchlist),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Stock'),
                ),
              IconButton(
                key: const ValueKey<String>('create_watchlist_button'),
                tooltip: 'New Watchlist',
                icon: const Icon(Icons.playlist_add),
                onPressed: () => _handleCreateWatchlist(context),
              ),
              if (activeWatchlist != null)
                PopupMenuButton<_WatchlistMenuAction>(
                  key: const ValueKey<String>('watchlist_more_menu'),
                  tooltip: 'Watchlist options',
                  onSelected: (_WatchlistMenuAction action) {
                    switch (action) {
                      case _WatchlistMenuAction.rename:
                        _handleRenameWatchlist(context, activeWatchlist);
                      case _WatchlistMenuAction.delete:
                        _handleDeleteWatchlist(context, activeWatchlist);
                    }
                  },
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<_WatchlistMenuAction>>[
                    PopupMenuItem<_WatchlistMenuAction>(
                      key: ValueKey<String>('rename_watchlist_menu_item'),
                      value: _WatchlistMenuAction.rename,
                      child: Text('Rename Watchlist'),
                    ),
                    PopupMenuItem<_WatchlistMenuAction>(
                      key: ValueKey<String>('delete_watchlist_menu_item'),
                      value: _WatchlistMenuAction.delete,
                      child: Text('Delete Watchlist'),
                    ),
                  ],
                ),
            ],
          ),
          body: _buildBody(context, state, activeWatchlist),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    WatchlistState state,
    Watchlist? activeWatchlist,
  ) {
    if (state.status == WatchlistStatus.loading && state.watchlists.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.watchlists.isEmpty || activeWatchlist == null) {
      return _EmptyWatchlistsView(
        onCreateWatchlist: () => _handleCreateWatchlist(context),
      );
    }

    return Column(
      children: <Widget>[
        _WatchlistSwitcherBar(
          watchlists: state.watchlists,
          activeWatchlistId: activeWatchlist.id,
          onSelect: (String watchlistId) {
            context.read<WatchlistBloc>().add(WatchlistSelected(watchlistId));
          },
        ),
        const Divider(height: 1),
        Expanded(
          child: activeWatchlist.symbols.isEmpty
              ? _EmptyStocksView(
                  watchlistName: activeWatchlist.name,
                  onAddStocks: () =>
                      _handleOpenStockPicker(context, activeWatchlist),
                )
              : ReorderableListView.builder(
                  key: ValueKey<String>(
                    'watchlist_reorder_list_${activeWatchlist.id}',
                  ),
                  buildDefaultDragHandles: false,
                  itemCount: activeWatchlist.symbols.length,
                  onReorderItem: (int oldIndex, int newIndex) {
                    final int blocNewIndex =
                        newIndex > oldIndex ? newIndex + 1 : newIndex;
                    context.read<WatchlistBloc>().add(
                          WatchlistStocksReordered(
                            watchlistId: activeWatchlist.id,
                            oldIndex: oldIndex,
                            newIndex: blocNewIndex,
                          ),
                        );
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final String symbol = activeWatchlist.symbols[index];
                    return WatchlistStockRow(
                      key: ValueKey<String>('${activeWatchlist.id}_$symbol'),
                      watchlistId: activeWatchlist.id,
                      symbol: symbol,
                      dragIndex: index,
                      onTap: onStockTap == null
                          ? null
                          : () => onStockTap!(symbol),
                      onRemove: () {
                        context.read<WatchlistBloc>().add(
                              WatchlistStockRemoved(
                                watchlistId: activeWatchlist.id,
                                symbol: symbol,
                              ),
                            );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _WatchlistSwitcherBar extends StatelessWidget {
  const _WatchlistSwitcherBar({
    required this.watchlists,
    required this.activeWatchlistId,
    required this.onSelect,
  });

  final List<Watchlist> watchlists;
  final String activeWatchlistId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final TradingColors colors = AppTheme.colorsOf(context);

    return Container(
      width: double.infinity,
      color: colors.surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: watchlists.map((Watchlist watchlist) {
            final bool isSelected = watchlist.id == activeWatchlistId;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: ValueKey<String>('watchlist_chip_${watchlist.id}'),
                label: Text('${watchlist.name} (${watchlist.symbols.length})'),
                selected: isSelected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (_) => onSelect(watchlist.id),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }
}

class _EmptyWatchlistsView extends StatelessWidget {
  const _EmptyWatchlistsView({required this.onCreateWatchlist});

  final VoidCallback onCreateWatchlist;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Center(
      key: const ValueKey<String>('empty_watchlists_state'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.bookmark_border,
              size: 48,
              color: colors.neutral,
            ),
            const SizedBox(height: 12),
            Text(
              'No watchlists yet',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Create a watchlist to organize and track live NSE stock quotes.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey<String>('empty_create_watchlist_button'),
              onPressed: onCreateWatchlist,
              icon: const Icon(Icons.add),
              label: const Text('Create Watchlist'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyStocksView extends StatelessWidget {
  const _EmptyStocksView({
    required this.watchlistName,
    required this.onAddStocks,
  });

  final String watchlistName;
  final VoidCallback onAddStocks;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Center(
      key: const ValueKey<String>('empty_stocks_state'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.show_chart,
              size: 48,
              color: colors.neutral,
            ),
            const SizedBox(height: 12),
            Text(
              'No stocks in $watchlistName',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Add stocks from the 10-stock market list to stream live prices here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey<String>('empty_add_stock_button'),
              onPressed: onAddStocks,
              icon: const Icon(Icons.add),
              label: const Text('Add Stocks'),
            ),
          ],
        ),
      ),
    );
  }
}
