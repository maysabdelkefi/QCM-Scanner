import 'package:flutter/material.dart';
import '../prepare/import_screen.dart';
import '../correct/correct_screen.dart';
import '../results/results_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QCM Scanner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MenuCard(
            icon: Icons.edit_note,
            title: '1. Préparer un examen',
            subtitle: '',
            onTap: () => _open(context, const ImportScreen()),
          ),
          _MenuCard(
            icon: Icons.photo_camera,
            title: '2. Corriger une copie',
            subtitle: '',
            onTap: () => _open(context, const CorrectScreen()),
          ),
          _MenuCard(
            icon: Icons.history,
            title: '3. Résultats',
            subtitle: '',
            onTap: () => _open(context, const ResultsScreen()),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        leading: Icon(icon, size: 32),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        onTap: onTap,
      ),
    );
  }
}