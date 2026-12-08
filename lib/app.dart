import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:trading_app/core/di/service_locator.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:trading_app/features/holdings/presentation/bloc/holdings_event.dart';
import 'package:trading_app/features/holdings/presentation/screens/holdings_screen.dart';
import 'package:trading_app/features/market/presentation/bloc/market_bloc.dart';
import 'package:trading_app/features/market/presentation/bloc/market_event.dart';
import 'package:trading_app/features/market/presentation/screens/market_screen.dart';
import 'package:trading_app/features/trade_ticket/domain/entities/order.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_bloc.dart';
import 'package:trading_app/features/trade_ticket/presentation/bloc/trade_ticket_event.dart';
import 'package:trading_app/features/trade_ticket/presentation/screens/trade_ticket_screen.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_bloc.dart';
import 'package:trading_app/features/watchlist/presentation/bloc/watchlist_event.dart';
import 'package:trading_app/features/watchlist/presentation/screens/watchlist_screen.dart';

class TradingApp extends StatelessWidget {
  const TradingApp({
    super.key,
    this.getIt,
    this.autoStartMarketFeed = true,
  });

  final GetIt? getIt;
  final bool autoStartMarketFeed;

  @override
  Widget build(BuildContext context) {
    final GetIt locator = getIt ?? sl;

    return MultiBlocProvider(
      providers: [
        BlocProvider<MarketBloc>(
          create: (_) {
            final MarketBloc bloc = locator<MarketBloc>();
            if (autoStartMarketFeed) {
              bloc.add(const MarketStarted());
            }
            return bloc;
          },
        ),
        BlocProvider<WatchlistBloc>(
          create: (_) =>
              locator<WatchlistBloc>()..add(const WatchlistLoadRequested()),
        ),
        BlocProvider<HoldingsBloc>(
          create: (_) => locator<HoldingsBloc>()..add(const HoldingsStarted()),
        ),
        BlocProvider<TradeTicketBloc>(
          create: (_) =>
              locator<TradeTicketBloc>()..add(const TradeTicketStarted()),
        ),
      ],
      child: MaterialApp(
        title: 'PulseTrade',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const MainShellScreen(),
      ),
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  void _openTradeTicket(
    BuildContext context,
    String symbol,
    OrderSide side,
  ) {
    context.read<TradeTicketBloc>().add(
          TradeTicketPreFilled(
            symbol: symbol,
            side: side,
          ),
        );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            const TradeTicketScreen(isPushedRoute: true),
      ),
    );
  }

  Widget _buildActiveTab(BuildContext context) {
    switch (_selectedIndex) {
      case 0:
        return MarketScreen(
          onStockTap: (String symbol) =>
              _openTradeTicket(context, symbol, OrderSide.buy),
        );
      case 1:
        return WatchlistScreen(
          onStockTap: (String symbol) =>
              _openTradeTicket(context, symbol, OrderSide.buy),
        );
      case 2:
        return const TradeTicketScreen(isPushedRoute: false);
      case 3:
        return HoldingsScreen(
          onHoldingTap: (String symbol) =>
              _openTradeTicket(context, symbol, OrderSide.sell),
        );
      default:
        return MarketScreen(
          onStockTap: (String symbol) =>
              _openTradeTicket(context, symbol, OrderSide.buy),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildActiveTab(context),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          if (index != _selectedIndex) {
            setState(() {
              _selectedIndex = index;
            });
          }
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            key: ValueKey<String>('nav_tab_market'),
            icon: Icon(Icons.show_chart),
            selectedIcon: Icon(Icons.show_chart),
            label: 'Market',
          ),
          NavigationDestination(
            key: ValueKey<String>('nav_tab_watchlist'),
            icon: Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark),
            label: 'Watchlist',
          ),
          NavigationDestination(
            key: ValueKey<String>('nav_tab_trade'),
            icon: Icon(Icons.swap_horiz),
            selectedIcon: Icon(Icons.swap_horiz),
            label: 'Trade',
          ),
          NavigationDestination(
            key: ValueKey<String>('nav_tab_holdings'),
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Holdings',
          ),
        ],
      ),
    );
  }
}
