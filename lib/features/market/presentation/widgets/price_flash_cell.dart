import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/decimal_math.dart';
import 'package:trading_app/features/market/domain/entities/market_tick.dart';
import 'package:trading_app/features/market/domain/entities/stock_quote.dart';

class PriceFlashCell extends StatefulWidget {
  const PriceFlashCell({
    super.key,
    required this.quote,
    this.flashDuration = const Duration(milliseconds: 350),
    this.onBuildDebug,
  });

  final StockQuote quote;
  final Duration flashDuration;
  @visibleForTesting
  final VoidCallback? onBuildDebug;

  @override
  State<PriceFlashCell> createState() => _PriceFlashCellState();
}

class _PriceFlashCellState extends State<PriceFlashCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  PriceDirection? _activeFlashDirection;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.flashDuration,
    );
  }

  @override
  void didUpdateWidget(covariant PriceFlashCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.flashDuration != oldWidget.flashDuration) {
      _controller.duration = widget.flashDuration;
    }

    if (widget.quote.tickSequence > oldWidget.quote.tickSequence &&
        widget.quote.lastTickDirection != PriceDirection.unchanged) {
      _activeFlashDirection = widget.quote.lastTickDirection;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildDebug?.call();

    final TradingColors colors = AppTheme.colorsOf(context);
    final ThemeData theme = Theme.of(context);
    final int changePaise = widget.quote.changePaise;
    final int changePercentHundredths = widget.quote.changePercentHundredths;

    final Color changeColor;
    if (changePaise > 0) {
      changeColor = colors.gain;
    } else if (changePaise < 0) {
      changeColor = colors.loss;
    } else {
      changeColor = colors.neutral;
    }

    final String ltpText = DecimalMath.formatRupees(widget.quote.ltpPaise);
    final String changeText = DecimalMath.formatRupees(
      changePaise,
      withSign: true,
    );
    final String percentText = DecimalMath.formatPercent(
      changePercentHundredths,
      withSign: true,
    );

    final Widget priceContent = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Text(
          ltpText,
          maxLines: 1,
          softWrap: false,
          style: (theme.textTheme.titleMedium ?? const TextStyle()).merge(
            AppTheme.tabularNumberStyle,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$changeText ($percentText)',
          maxLines: 1,
          softWrap: false,
          style: (theme.textTheme.bodySmall ?? const TextStyle())
              .copyWith(color: changeColor, fontWeight: FontWeight.w600)
              .merge(AppTheme.tabularNumberStyle),
        ),
      ],
    );

    return AnimatedBuilder(
      animation: _controller,
      child: priceContent,
      builder: (BuildContext context, Widget? child) {
        final Color backgroundColor;
        if (_controller.isAnimating && _activeFlashDirection != null) {
          final Color baseFlash = _activeFlashDirection == PriceDirection.up
              ? colors.gainFlash
              : colors.lossFlash;
          backgroundColor = Color.lerp(
                baseFlash,
                baseFlash.withValues(alpha: 0.0),
                _controller.value,
              ) ??
              Colors.transparent;
        } else {
          backgroundColor = Colors.transparent;
        }

        return DecoratedBox(
          key: ValueKey<String>('price_flash_box_${widget.quote.symbol}'),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: child,
          ),
        );
      },
    );
  }
}
