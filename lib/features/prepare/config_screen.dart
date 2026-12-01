import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../core/grid_layout.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/version_model.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/services/grid_pdf_service.dart';
import '../../data/services/pdf_service.dart';
import '../../data/services/version_generator.dart';

class ConfigScreen extends StatefulWidget {
  final ExamModel exam;
  const ConfigScreen({super.key, required this.exam});

  @override
  State<ConfigScreen> createState() => _ConfigScreenState();
}

class _ConfigScreenState extends State<ConfigScreen> {
  final _repo = ExamRepository();
  final _pdf = PdfService();
  final _grids = GridPdfService();

  late int _questionCount = widget.exam.questions.length;
  int _versionCount = 2;
  int _pagesPerVersion = 1;
  List<ExamVersion>? _versions;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final saved = await _repo.getVersions(widget.exam.id);
      if (!mounted) return;
      setState(() {
        if (saved.isNotEmpty) {
          _versions = saved;
          _versionCount = saved.length;
          _questionCount = saved.first.questions.length;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Erreur de lecture de la base : $e';
      });
    }
  }

  Future<void> _generate() async {
    if (_versions != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Régénérer les versions ?'),
          content: const Text(
              'Les versions enregistrées seront remplacées. Les grilles déjà '
              'imprimées ne correspondront plus au nouveau corrigé.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Régénérer')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    try {
      final versions = VersionGenerator().generate(
        widget.exam,
        versionCount: _versionCount,
        questionCount: _questionCount,
      );
      await _repo.saveVersions(widget.exam.id, versions);
      if (!mounted) return;
      setState(() {
        _versions = versions;
        _error = null;
      });
      _snack('Versions enregistrées sur le téléphone.');
    } on VersionGenerationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Erreur : $e');
    }
  }

  Future<void> _printSubjects(List<ExamVersion> versions, String name) async {
    try {
      final bytes = await _pdf.buildSubjects(widget.exam, versions);
      await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
    } catch (e) {
      _snack('Erreur PDF : $e');
    }
  }

  Future<void> _printKeys() async {
    try {
      final bytes = await _pdf.buildAnswerKeys(widget.exam, _versions!);
      await Printing.layoutPdf(name: 'corriges', onLayout: (_) async => bytes);
    } catch (e) {
      _snack('Erreur PDF : $e');
    }
  }

  Future<void> _printGrids() async {
    final versions = _versions!;
    if (versions.first.questions.length > GridLayout.maxQuestions) {
      _snack('Une grille accepte au maximum ${GridLayout.maxQuestions} '
          'questions. Réduisez le nombre de questions.');
      return;
    }
    try {
      final bytes = await _grids.build(widget.exam, versions,
          pagesPerVersion: _pagesPerVersion);
      await Printing.layoutPdf(name: 'grilles', onLayout: (_) async => bytes);
    } catch (e) {
      _snack('Erreur PDF : $e');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _keyText(ExamVersion v) {
    final key = v.answerKey;
    return [
      for (var i = 0; i < key.length; i++) '${i + 1}: ${key[i].join("+")}'
    ].join('   ');
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.exam.questions.length;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Configuration')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(widget.exam.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                _Counter(
                  label: 'Nombre de versions',
                  value: _versionCount,
                  min: 1,
                  max: VersionGenerator.maxVersions,
                  onChanged: (v) => setState(() => _versionCount = v),
                ),
                _Counter(
                  label: 'Nombre de questions',
                  value: _questionCount,
                  min: 1,
                  max: total,
                  onChanged: (v) => setState(() => _questionCount = v),
                ),
                _Counter(
                  label: 'Pages de grilles par version (6 étudiants/page)',
                  value: _pagesPerVersion,
                  min: 1,
                  max: 20,
                  onChanged: (v) => setState(() => _pagesPerVersion = v),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _generate,
                  icon: const Icon(Icons.shuffle),
                  label: Text(_versions == null
                      ? 'Générer les versions'
                      : 'Régénérer les versions'),
                ),
                if (_error != null)
                  Card(
                    color: theme.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_error!),
                    ),
                  ),
                if (_versions != null) ...[
                  const SizedBox(height: 16),
                  Text('${_versions!.length} version(s) enregistrée(s)',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _printSubjects(_versions!, 'sujets'),
                        icon: const Icon(Icons.print),
                        label: const Text('Imprimer tous les sujets'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _printKeys,
                        icon: const Icon(Icons.fact_check),
                        label: const Text('Imprimer les corrigés'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _printGrids,
                        icon: const Icon(Icons.grid_on),
                        label: const Text('Imprimer les grilles'),
                      ),
                    ],
                  ),
                  for (final v in _versions!)
                    ExpansionTile(
                      title: Text('Version ${v.label}'),
                      subtitle: const Text('Corrigé'),
                      childrenPadding: const EdgeInsets.all(16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_keyText(v)),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _printSubjects([v], 'sujet_version_${v.label}'),
                          icon: const Icon(Icons.print),
                          label: Text('Imprimer la version ${v.label}'),
                        ),
                      ],
                    ),
                ],
              ],
            ),
    );
  }
}

class _Counter extends StatelessWidget {
  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;

  const _Counter({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 32,
          child: Text('$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}