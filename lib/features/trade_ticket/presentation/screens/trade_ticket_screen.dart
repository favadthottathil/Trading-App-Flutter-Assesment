import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_bloc.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_event.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_state.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/order_confirmation_screen.dart';

class TradeTicketScreen extends StatefulWidget {
  const TradeTicketScreen({
    super.key,
    this.isPushedRoute = false,
  });

  final bool isPushedRoute;

  @override
  State<TradeTicketScreen> createState() => _TradeTicketScreenState();
}

class _TradeTicketScreenState extends State<TradeTicketScreen> {
  late final TextEditingController _quantityController;

  @override
  void initState() {
    super.initState();
    final String initialRawQty =
        context.read<TradeTicketBloc>().state.rawQuantity;
    _quantityController = TextEditingController(text: initialRawQty);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return BlocListener<TradeTicketBloc, TradeTicketState>(
      listenWhen: (TradeTicketState previous, TradeTicketState current) =>
          previous.rawQuantity != current.rawQuantity ||
          (previous.lastExecutedOrder != current.lastExecutedOrder &&
              current.lastExecutedOrder != null),
      listener: (BuildContext context, TradeTicketState state) {
        if (_quantityController.text != state.rawQuantity) {
          _quantityController.value = TextEditingValue(
            text: state.rawQuantity,
            selection: TextSelection.collapsed(
              offset: state.rawQuantity.length,
            ),
          );
        }

        final Order? executedOrder = state.lastExecutedOrder;
        if (executedOrder != null) {
          context.read<TradeTicketBloc>().add(
                const TradeTicketResetAfterSubmission(),
              );
          final NavigatorState navigator = Navigator.of(context);
          final MaterialPageRoute<void> route = MaterialPageRoute<void>(
            builder: (BuildContext _) =>
                OrderConfirmationScreen(order: executedOrder),
          );
          if (widget.isPushedRoute) {
            navigator.pushReplacement(route);
          } else {
            navigator.push(route);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Trade'),
          leading: widget.isPushedRoute
              ? IconButton(
                  key: const ValueKey<String>('trade_back_button'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
        ),
        body: BlocBuilder<TradeTicketBloc, TradeTicketState>(
          builder: (BuildContext context, TradeTicketState state) {
            final StockMetadata? stockMeta =
                kMarketStockBySymbol[state.selectedSymbol];
            final String companyName =
                stockMeta?.companyName ?? state.selectedSymbol;
            final bool isBuy = state.side == OrderSide.buy;
            final Color sideColor = isBuy ? colors.gain : colors.loss;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _WalletAndHoldingCard(
                    walletBalancePaise: state.walletBalancePaise,
                    heldQuantity: state.heldQuantityForSelectedSymbol,
                    selectedSymbol: state.selectedSymbol,
                  ),
                  const SizedBox(height: 14),
                  _StockSelectorField(
                    selectedSymbol: state.selectedSymbol,
                    onChanged: (String symbol) {
                      context
                          .read<TradeTicketBloc>()
                          .add(TradeTicketSymbolChanged(symbol));
                    },
                  ),
                  const SizedBox(height: 14),
                  _LiveQuoteCard(
                    symbol: state.selectedSymbol,
                    companyName: companyName,
                    liveLtpPaise: state.liveLtpPaise,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<OrderSide>(
                    key: const ValueKey<String>('trade_side_toggle'),
                    segments: const <ButtonSegment<OrderSide>>[
                      ButtonSegment<OrderSide>(
                        value: OrderSide.buy,
                        label: Text('Buy'),
                        icon: Icon(Icons.add_circle_outline),
                      ),
                      ButtonSegment<OrderSide>(
                        value: OrderSide.sell,
                        label: Text('Sell'),
                        icon: Icon(Icons.remove_circle_outline),
                      ),
                    ],
                    selected: <OrderSide>{state.side},
                    onSelectionChanged: (Set<OrderSide> selected) {
                      if (selected.isNotEmpty) {
                        context
                            .read<TradeTicketBloc>()
                            .add(TradeTicketSideChanged(selected.first));
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey<String>('trade_quantity_field'),
                    controller: _quantityController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'Quantity (Whole Shares)',
                      hintText: 'e.g. 5',
                      errorText: state.inlineError,
                      errorMaxLines: 2,
                      suffixText: 'Qty',
                    ),
                    onChanged: (String rawValue) {
                      context
                          .read<TradeTicketBloc>()
                          .add(TradeTicketQuantityChanged(rawValue));
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Estimated Order Value',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                        Text(
                          DecimalMath.formatRupees(
                            state.projectedOrderValuePaise,
                          ),
                          key: const ValueKey<String>('trade_order_value'),
                          style: theme.textTheme.titleMedium
                              ?.merge(AppTheme.tabularNumberStyle),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey<String>('trade_submit_button'),
                    onPressed: (state.canSubmit && !state.isSubmitting)
                        ? () {
                            context
                                .read<TradeTicketBloc>()
                                .add(const TradeTicketSubmitted());
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: sideColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: state.isSubmitting
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('Executing Order...'),
                            ],
                          )
                        : Text(
                            isBuy ? 'Place Buy Order' : 'Place Sell Order',
                          ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Recent Orders',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  _RecentOrdersSection(orders: state.recentOrders),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WalletAndHoldingCard extends StatelessWidget {
  const _WalletAndHoldingCard({
    required this.walletBalancePaise,
    required this.heldQuantity,
    required this.selectedSymbol,
  });

  final int walletBalancePaise;
  final int heldQuantity;
  final String selectedSymbol;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Available Wallet',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  DecimalMath.formatRupees(walletBalancePaise),
                  key: const ValueKey<String>('trade_wallet_balance'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium
                      ?.merge(AppTheme.tabularNumberStyle),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  'Held ($selectedSymbol)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '$heldQuantity Qty',
                  key: const ValueKey<String>('trade_held_quantity'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium
                      ?.merge(AppTheme.tabularNumberStyle),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockSelectorField extends StatelessWidget {
  const _StockSelectorField({
    required this.selectedSymbol,
    required this.onChanged,
  });

  final String selectedSymbol;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Select Stock',
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const ValueKey<String>('trade_symbol_selector'),
              value: selectedSymbol,
              isExpanded: true,
              items: kMarketStocks.map((StockMetadata stock) {
                return DropdownMenuItem<String>(
                  key: ValueKey<String>('trade_symbol_item_${stock.symbol}'),
                  value: stock.symbol,
                  child: Text(
                    '${stock.symbol} · ${stock.companyName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                );
              }).toList(growable: false),
              onChanged: (String? nextSymbol) {
                if (nextSymbol != null && nextSymbol != selectedSymbol) {
                  onChanged(nextSymbol);
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveQuoteCard extends StatelessWidget {
  const _LiveQuoteCard({
    required this.symbol,
    required this.companyName,
    required this.liveLtpPaise,
  });

  final String symbol;
  final String companyName;
  final int liveLtpPaise;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  symbol,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  companyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'Live LTP',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: 2),
              Text(
                DecimalMath.formatRupees(liveLtpPaise),
                key: const ValueKey<String>('trade_live_ltp'),
                style: theme.textTheme.titleLarge
                    ?.merge(AppTheme.tabularNumberStyle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentOrdersSection extends StatelessWidget {
  const _RecentOrdersSection({required this.orders});

  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);

    if (orders.isEmpty) {
      return Container(
        key: const ValueKey<String>('trade_recent_orders_empty'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          'No orders executed yet.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    return Container(
      key: const ValueKey<String>('trade_recent_orders_list'),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: orders.length,
        separatorBuilder: (BuildContext _, int _) => const Divider(height: 1),
        itemBuilder: (BuildContext context, int index) {
          final Order order = orders[index];
          final bool isBuy = order.side == OrderSide.buy;
          final Color sideColor = isBuy ? colors.gain : colors.loss;
          final String formattedTime =
              DateFormat('dd MMM, HH:mm:ss').format(order.createdAt.toLocal());

          return Padding(
            key: ValueKey<String>('recent_order_${order.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            order.symbol,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: sideColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              order.side.label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: sideColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.quantity} × ${DecimalMath.formatRupees(order.executionPricePaise)} · $formattedTime',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall
                            ?.merge(AppTheme.tabularNumberStyle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  DecimalMath.formatRupees(order.totalValuePaise),
                  style: theme.textTheme.titleSmall
                      ?.merge(AppTheme.tabularNumberStyle),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
