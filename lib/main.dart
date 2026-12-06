import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/safety_provider.dart';
import 'services/notification_service.dart';
import 'views/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const HerSafeWalkApp());
}

class HerSafeWalkApp extends StatelessWidget {
  final SafetyProvider? provider;

  const HerSafeWalkApp({super.key, this.provider});

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'HerSafeWalk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD92D58),
          primary: const Color(0xFFD92D58),
          secondary: const Color(0xFF0F9D8A),
          surface: const Color(0xFFFDF8FA),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Color(0xFFFDF8FA),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          color: Colors.white,
        ),
      ),
      home: const MainShell(),
    );

    if (provider != null) {
      return ChangeNotifierProvider.value(value: provider!, child: app);
    }

    return ChangeNotifierProvider(
      create: (_) => SafetyProvider()..init(),
      child: app,
    );
  }
}
