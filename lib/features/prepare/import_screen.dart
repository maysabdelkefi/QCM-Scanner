import 'package:flutter/material.dart';
import '../../data/models/exam_model.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/services/json_import_service.dart';
import 'config_screen.dart';

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _service = JsonImportService();
  final _repo = ExamRepository();

  ExamModel? _exam; // dernier examen importé (résumé)
  List<SavedExam> _saved = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final list = await _repo.listExams();
      if (!mounted) return;
      setState(() => _saved = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Erreur de lecture de la base : $e');
    }
  }

  Future<void> _import() async {
    try {
      final exam = await _service.pickAndParse();
      if (exam == null) return;
      await _repo.saveExam(exam);
      await _loadSaved();
      if (!mounted) return;
      setState(() {
        _exam = exam;
        _error = null;
      });
    } on ExamFormatException catch (e) {
      setState(() {
        _exam = null;
        _error = e.message;
      });
    } catch (e) {
      setState(() {
        _exam = null;
        _error = 'Erreur inattendue : $e';
      });
    }
  }

  Future<void> _openConfig(ExamModel exam) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ConfigScreen(exam: exam)),
    );
    _loadSaved(); // le nombre de versions a pu changer
  }

  Future<void> _delete(SavedExam s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cet examen ?'),
        content: Text(
            '"${s.exam.title}" et ses versions seront supprimés du téléphone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.deleteExam(s.exam.id);
    if (_exam?.id == s.exam.id) _exam = null;
    await _loadSaved();
  }

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Préparer un examen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _import,
            icon: const Icon(Icons.upload_file),
            label: const Text('Importer un fichier JSON'),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          if (_exam != null) _Summary(exam: _exam!, onConfigure: () => _openConfig(_exam!)),
          const SizedBox(height: 16),
          Text('Examens enregistrés', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_saved.isEmpty)
            const Text('Aucun examen enregistré pour le moment.'),
          for (final s in _saved)
            Card(
              child: ListTile(
                title: Text(s.exam.title),
                subtitle: Text(
                    '${s.exam.questions.length} questions - '
                    '${s.versionCount} version(s) - ${_date(s.createdAt)}'),
                onTap: () => _openConfig(s.exam),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(s),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final ExamModel exam;
  final VoidCallback onConfigure;
  const _Summary({required this.exam, required this.onConfigure});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Examen importé et enregistré',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(exam.title, style: Theme.of(context).textTheme.titleLarge),
            Text('Matière : ${exam.subject}'),
            Text('${exam.questions.length} questions'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onConfigure,
              icon: const Icon(Icons.tune),
              label: const Text('Configurer et générer les versions'),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Voir les questions'),
              children: [
                for (var i = 0; i < exam.questions.length; i++)
                  ListTile(
                    dense: true,
                    title: Text('${i + 1}. ${exam.questions[i].text}'),
                    subtitle: Text(
                        'Bonne(s) réponse(s) : ${exam.questions[i].correctIds.join(", ")}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}