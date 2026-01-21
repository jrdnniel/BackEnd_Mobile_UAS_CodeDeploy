// lib/main.dart
import 'package:flutter/foundation.dart'; // [PENTING] Untuk kIsWeb
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'firebase_options.dart'; 
import 'login_page.dart';
import 'register_page.dart';  
import 'home_page.dart';
import 'about_page.dart';
import 'language_helper.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("Menangani pesan background: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 1. Inisialisasi Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 2. Inisialisasi AdMob SDK (Hanya di HP, bukan Web)
  if (!kIsWeb) {
    await MobileAds.instance.initialize();
  }

  // 3. Load Bahasa
  await LanguageHelper.init();

  // 4. Setup Notifikasi (Hanya di HP untuk handler background)
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kopi Pintar',
      debugShowCheckedModeBanner: false, 
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6F4E37), 
          primary: const Color(0xFF6F4E37),
          secondary: const Color(0xFFC08B5C),
          surface: const Color(0xFFF9F5F0),
        ),
        scaffoldBackgroundColor: const Color(0xFFF9F5F0), 
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF9F5F0),
          elevation: 0, 
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Color(0xFF4A3B32),
            fontSize: 20, 
            fontWeight: FontWeight.bold
          ),
          iconTheme: IconThemeData(color: Color(0xFF4A3B32)),
        ),
        cardTheme: CardThemeData( 
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Colors.white,
          surfaceTintColor: Colors.white,
        ),
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),  
        '/home': (context) => const HomePage(),
        '/about': (context) => const AboutPage(), 
      },
    );
  }
}