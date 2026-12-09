// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/main_navigation_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // .env（APIキー）を読み込む。無くてもアプリ自体は起動し、AI画面で案内を出す。
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('.env を読み込めませんでした: $e');
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Childcare Support App',
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('ja', 'JP'),
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),

      builder: (context, child){
        if (child == null) return const SizedBox.shrink();
        final width = MediaQuery.sizeOf(context).width;
        if (width >= 600){
          return ColoredBox(
            color: const Color(0xFFF5F5F7),
            child:Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: child,
              ),
            ),
          );
      }
        return child;
      },
      home: const MainNavigationScreen(), // 共通ナビゲーション画面を表示
    );
  }
}