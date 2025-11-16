import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Настройки'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Text(
          'Настройки приложения\n(в разработке)',
          style: TextStyle(
            fontSize: 18,
            color: Color(0xFF8B4513),
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}