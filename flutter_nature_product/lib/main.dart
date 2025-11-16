import 'package:flutter/material.dart';
import 'package:flutter_nature_product/landing.dart';
import 'package:flutter_nature_product/pages/auth.dart';
import 'package:flutter_nature_product/pages/navLanding.dart';
import 'package:flutter_nature_product/pages/reg.dart';
import 'package:flutter_nature_product/pages/user/faq_page.dart';
import 'package:flutter_nature_product/pages/user/instructions_page.dart';
import 'package:flutter_nature_product/pages/user/orders_page.dart';
import 'package:flutter_nature_product/pages/user/profile_page.dart';
import 'package:flutter_nature_product/pages/user/settings_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: 'https://xfbrrnakfzhvdrtsanax.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhmYnJybmFrZnpodmRydHNhbmF4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjMwNjAzMjcsImV4cCI6MjA3ODYzNjMyN30.Lg1qvHXZkR1O7TFTHAqB0vvtHtY2wui1shJ_K47uIHE',
  );
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'НатурПродукт',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Color(0xFF27AE60),
          primary: Color(0xFF27AE60),
        ),
        scaffoldBackgroundColor: Color(0xFFFDF6E3),
        appBarTheme: AppBarTheme(
          backgroundColor: Color(0xFF27AE60),
          foregroundColor: Colors.white,
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => AuthWrapper(),
        '/auth': (context) => AuthPage(),
        '/reg': (context) => RegPage(),
        '/landing': (context) => LandingPage(),
        '/main': (context) => NavlandingPage(),
        // Добавляем новые маршруты
        '/profile': (context) => ProfilePage(),
        '/orders': (context) => OrdersPage(),
        '/settings': (context) => SettingsPage(),
        '/instructions': (context) => InstructionsPage(),
        '/faq': (context) => FAQPage(),
      },
    );
  }
}

// Обертка для проверки аутентификации
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final _supabase = Supabase.instance.client;

  @override
  Widget build(BuildContext context) {
    final session = _supabase.auth.currentSession;
    
    if (session != null) {
      return NavlandingPage();
    } else {
      return LandingPage();
    }
  }
}