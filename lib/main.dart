import 'package:flutter/material.dart';
import 'features/home/home_screen.dart';

void main() => runApp(const QcmScannerApp());

class QcmScannerApp extends StatelessWidget {
  const QcmScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QCM Scanner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}