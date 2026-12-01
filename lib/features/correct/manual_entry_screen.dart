import 'package:flutter/material.dart';
import '../../data/models/copy_result.dart';
import '../../data/models/version_model.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/services/grader.dart';
import '../../data/services/results_store.dart';

/// Saisie manuelle de secours : l'utilisateur choisit l'examen et la version,
/// coche les réponses de l'étudiant, puis enregistre (même format que l'OMR).
class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({super.key});

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  final _repo = ExamRepository();
  final _store = ResultsStore();

  final _last = TextEditingController();
  final _first = TextEditingController();
  final _group = TextEditingController();

  bool _loading = true;
  bool _loadingVersions = false;
  String? _error;

  List<({String id, String title})> _exams = [];
  String? _examId;
  List<ExamVersion> _versions = [];
  ExamVersion? _version;
  List<Set<String>> _marked = [];

  @override
  void initState() {
    super.initState();
    _loadExams();
  }

  @override
  void dispose() {
    _last.dispose();
    _first.dispose();
    _group.dispose();
    super.dispose();
  }

  Future<void> _loadExams() async {
    try {
      final list = await _repo.listExams();
      if (!mounted) return;
      setState(() {
        _exams = [for (final s in list) (id: s.exam.id, title: s.exam.title)];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger les examens : $e';
      });
    }
  }

  Future<void> _selectExam(String? id) async {
    if (id == null) return;
    setState(() {
      _examId = id;
      _versions = [];
      _version = null;
      _marked = [];
      _loadingVersions = true;
      _error = null;
    });
    try {
      final found = <ExamVersion>[];
      for (var i = 0; i < 26; i++) {
        final v = await _repo.getVersion(id, String.fromCharCode(65 + i));
        if (v == null) break;
        found.add(v);
      }
      if (!mounted) return;
      setState(() {
        _versions = found;
        _loadingVersions = false;
        if (found.isEmpty) {
          _error = 'Aucune version enregistrée pour cet examen. '
              'Générez les versions d\'abord.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingVersions = false;
        _error = 'Erreur : $e';
      });
    }
  }

  void _selectVersion(ExamVersion? v) {
    if (v == null) return;
    setState(() {
      _version = v;
      _marked = [for (var i = 0; i < v.questions.length; i++) <String>{}];
    });
  }

  void _toggle(int q, String letter) {
    setState(() {
      if (!_marked[q].add(letter)) _marked[q].remove(letter);
    });
  }

  String get _examTitle =>
      _exams.firstWhere((e) => e.id == _examId).title;

  Future<void> _save(GradeResult grade) async {
    final lastName = _last.text.trim();
    if (lastName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le nom est obligatoire')));
      return;
    }
    final v = _version!;
    await _store.add(CopyResult(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      examId: v.examId,
      examTitle: _examTitle,
      versionLabel: v.label,
      lastName: lastName,
      firstName: _first.text.trim(),
      group: _group.text.trim(),
      score20: grade.score20,
      correctCount: grade.correctCount,
      total: grade.total,
      createdAt: DateTime.now(),
      marked: [for (final s in _marked) (s.toList()..sort())],
      expected: [for (final q in grade.questions) (q.expected.toList()..sort())],
    ));
    if (!mounted) return;
    // Prêt pour l'étudiant suivant (examen et version conservés)
    setState(() {
      _last.clear();
      _first.clear();
      _marked = [for (var i = 0; i < v.questions.length; i++) <String>{}];
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Copie de $lastName enregistrée')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Saisie manuelle')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _exams.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                        'Aucun examen enregistré. Importez un examen et '
                        'générez les versions d\'abord.',
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DropdownButtonFormField<String>(
                      value: _examId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Examen', border: OutlineInputBorder()),
                      items: [
                        for (final e in _exams)
                          DropdownMenuItem(
                              value: e.id,
                              child:
                                  Text(e.title, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: _selectExam,
                    ),
                    const SizedBox(height: 12),
                    if (_loadingVersions) const LinearProgressIndicator(),
                    if (_versions.isNotEmpty)
                      DropdownButtonFormField<ExamVersion>(
                        value: _version,
                        decoration: const InputDecoration(
                            labelText: 'Version (écrite sur la feuille)',
                            border: OutlineInputBorder()),
                        items: [
                          for (final v in _versions)
                            DropdownMenuItem(
                                value: v, child: Text('Version ${v.label}')),
                        ],
                        onChanged: _selectVersion,
                      ),
                    if (_error != null)
                      Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_error!),
                        ),
                      ),
                    if (_version != null) ..._form(theme),
                  ],
                ),
    );
  }

  List<Widget> _form(ThemeData theme) {
    final grade = Grader.grade(_version!, _marked);
    return [
      const SizedBox(height: 16),
      TextField(
        controller: _last,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
            labelText: 'Nom', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _first,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
            labelText: 'Prénom', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _group,
        decoration: const InputDecoration(
            labelText: 'Classe / Groupe', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${grade.score20.toStringAsFixed(2)} / 20',
                  style: theme.textTheme.headlineMedium),
              Text('${grade.correctCount} / ${grade.total}'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: () => _save(grade),
        icon: const Icon(Icons.save),
        label: const Text('Enregistrer cette copie'),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < grade.total; i++) _row(i, grade.questions[i]),
    ];
  }

  Widget _row(int i, QuestionGrade g) {
    final IconData icon;
    final Color color;
    if (g.status == AnswerStatus.correct) {
      icon = Icons.check_circle;
      color = Colors.green.shade700;
    } else if (g.status == AnswerStatus.incorrect) {
      icon = Icons.cancel;
      color = Colors.red.shade700;
    } else {
      icon = Icons.remove_circle_outline;
      color = Colors.grey;
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text('${i + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Wrap(spacing: 6, children: [
                for (final l in const ['A', 'B', 'C', 'D'])
                  FilterChip(
                    label: Text(l),
                    selected: _marked[i].contains(l),
                    onSelected: (_) => _toggle(i, l),
                  ),
              ]),
            ),
            Icon(icon, color: color),
          ],
        ),
      ),
    );
  }
}