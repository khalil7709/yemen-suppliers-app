import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/constants.dart';
import 'core/utils.dart';
import 'screens/shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyAWwwSmlgsYE0QiEaBtNf0S53tO4jE2eTA",
      authDomain: "yamen-papa.firebaseapp.com",
      projectId: "yamen-papa",
      storageBucket: "yamen-papa.firebasestorage.app",
      messagingSenderId: "924466904394",
      appId: "1:924466904394:web:043ddc2ace3230048ad5b3",
    ),
  );
  runApp(const ShoplyApp());
}

class ShoplyApp extends StatelessWidget {
  const ShoplyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(
        title: 'Shoply | شوبلي',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: kPrimary,
          scaffoldBackgroundColor: const Color(0xFFF3F5F8),
          colorScheme: ColorScheme.fromSeed(seedColor: kPrimary, primary: kPrimary),
          appBarTheme: const AppBarTheme(backgroundColor: kPrimary, foregroundColor: Colors.white, elevation: 0),
        ),
        home: const MainShellScreen(),
      ),
    );
  }
}
