import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force portrait + landscape, lock status bar style
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF050A05),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const TacticalMessengerApp());
}

class TacticalMessengerApp extends StatelessWidget {
  const TacticalMessengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TACTICAL MESSENGER',
      debugShowCheckedModeBanner: false,
      theme: buildTacticalTheme(),
      home: const SplashScreen(),
    );
  }
}
