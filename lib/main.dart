import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const RpgCompanionApp());
}

class RpgCompanionApp extends StatelessWidget {
  const RpgCompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Soporte de Rol',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
