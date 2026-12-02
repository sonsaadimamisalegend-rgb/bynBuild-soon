import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:workmanager/workmanager.dart';
import 'core/store.dart';
import 'screens/login_screen.dart';
import 'screens/home_shell.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await LimitEnforcer.run();
    } catch (_) {}
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  final store = await Store.load();
  runApp(TendaApp(store: store));
}

class TendaApp extends StatelessWidget {
  final Store store;
  const TendaApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFFFF6A00));
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => MaterialApp(
        title: 'تيندا الذكي',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(colorScheme: scheme, useMaterial3: true),
        home: store.loggedIn ? HomeShell(store: store) : LoginScreen(store: store),
      ),
    );
  }
}
