import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:trading_app/core/constants/market_stocks.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.order,
  });

  final Order order;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TradingColors colors = AppTheme.colorsOf(context);
    final bool isBuy = order.side == OrderSide.buy;
    final Color sideColor = isBuy ? colors.gain : colors.loss;
    final String companyName =
        kMarketStockBySymbol[order.symbol]?.companyName ?? order.symbol;
    final String formattedTimestamp =
        DateFormat('dd MMM yyyy, HH:mm:ss').format(order.createdAt.toLocal());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Confirmation'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: sideColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: sideColor,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Order Executed',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${order.symbol} · $companyName',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.textTheme.bodySmall?.color,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      key: const ValueKey<String>('confirmation_side_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: sideColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        order.side.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: sideColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: <Widget>[
                    _ConfirmationDetailRow(
                      label: 'Order ID',
                      value: order.id,
                      valueKey: const ValueKey<String>('confirmation_order_id'),
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Symbol',
                      value: order.symbol,
                      valueKey: const ValueKey<String>('confirmation_symbol'),
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Quantity',
                      value: order.quantity.toString(),
                      valueKey: const ValueKey<String>('confirmation_quantity'),
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Execution Price',
                      value: DecimalMath.formatRupees(
                        order.executionPricePaise,
                      ),
                      valueKey: const ValueKey<String>(
                        'confirmation_execution_price',
                      ),
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Total Value',
                      value: DecimalMath.formatRupees(order.totalValuePaise),
                      valueKey: const ValueKey<String>(
                        'confirmation_total_value',
                      ),
                      emphasize: true,
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Wallet Balance After',
                      value: DecimalMath.formatRupees(
                        order.walletBalanceAfterPaise,
                      ),
                      valueKey: const ValueKey<String>(
                        'confirmation_wallet_after',
                      ),
                    ),
                    const Divider(height: 20),
                    _ConfirmationDetailRow(
                      label: 'Executed At',
                      value: formattedTimestamp,
                      valueKey: const ValueKey<String>(
                        'confirmation_created_at',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const ValueKey<String>('order_confirmation_done_button'),
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmationDetailRow extends StatelessWidget {
  const _ConfirmationDetailRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? valueStyle = (emphasize
            ? theme.textTheme.titleMedium
            : theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))
        ?.merge(AppTheme.tabularNumberStyle);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            key: valueKey,
            textAlign: TextAlign.end,
            style: valueStyle,
          ),
        ),
      ],
    );
  }
}
