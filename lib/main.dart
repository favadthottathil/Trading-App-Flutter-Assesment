import 'package:material_ui/material_ui.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/di/service_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const TradingApp());
}
