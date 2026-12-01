import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/omr/omr_engine.dart';
import '../../core/omr/omr_image_loader.dart';
import '../../data/models/copy_result.dart';
import '../../data/models/version_model.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/services/grader.dart';
import '../../data/services/results_store.dart';
import 'manual_entry_screen.dart';

class _ScanOutcome {
  final ScanResult? result;
  final String? error;
  const _ScanOutcome({this.result, this.error});
}

/// Exécutée dans un isolate (pour ne pas bloquer l'interface).
_ScanOutcome _scanInIsolate(String path) {
  try {
    return _ScanOutcome(result: OmrEngine.scan(OmrImageLoader.loadGray(path)));
  } on OmrException catch (e) {
    return _ScanOutcome(error: e.message);
  } catch (e) {
    return _ScanOutcome(error: 'Erreur d\'analyse : $e');
  }
}

class CorrectScreen extends StatefulWidget {
  const CorrectScreen({super.key});

  @override
  State<CorrectScreen> createState() => _CorrectScreenState();
}

class _CorrectScreenState extends State<CorrectScreen> {
  final _picker = ImagePicker();
  final _repo = ExamRepository();
  final _store = ResultsStore();

  bool _busy = false;
  String? _error;
  String? _imagePath;
  String _examTitle = '';
  ExamVersion? _version;
  List<Set<String>> _marked = [];
  List<Set<String>> _uncertain = [];
  final Set<int> _reviewed = {};

  // ---------------------------------------------------------------------
  // Capture + analyse
  // ---------------------------------------------------------------------
  Future<void> _pick(ImageSource source) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 92,
      );
    } catch (e) {
      setState(
          () => _error = 'Impossible d\'ouvrir la caméra ou la galerie : $e');
      return;
    }
    if (file == null) return;
    final path = file.path;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final outcome = await compute(_scanInIsolate, path);
      if (outcome.error != null) throw OmrException(outcome.error!);
      final scan = outcome.result!;
      final p = scan.payload;

      final version = await _repo.getVersion(p.examId, p.versionLabel);
      if (version == null) {
        throw OmrException(
            'La version ${p.versionLabel} de cet examen n\'est pas enregistrée '
            'sur ce téléphone. Importez l\'examen et générez les versions '
            'avant de corriger.');
      }
      if (version.questions.length != p.questionCount) {
        throw OmrException(
            'Le QR indique ${p.questionCount} questions, mais la version '
            'enregistrée en contient ${version.questions.length}.');
      }

      var title = '';
      for (final s in await _repo.listExams()) {
        if (s.exam.id == p.examId) title = s.exam.title;
      }

      final sheet = DetectedSheet.fromFills(scan.fills);
      if (!mounted) return;
      setState(() {
        _imagePath = path;
        _examTitle = title;
        _version = version;
        _marked = sheet.marked;
        _uncertain = sheet.uncertain;
        _reviewed.clear();
        _busy = false;
      });
    } on OmrException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Erreur : $e';
      });
    }
  }

  // ---------------------------------------------------------------------
  // Enregistrement
  // ---------------------------------------------------------------------
  Future<void> _save(GradeResult grade) async {
    final last = TextEditingController();
    final first = TextEditingController();
    final group = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enregistrer la copie'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: last,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Nom')),
            TextField(
                controller: first,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Prénom')),
            TextField(
                controller: group,
                decoration:
                    const InputDecoration(labelText: 'Classe / Groupe')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enregistrer')),
        ],
      ),
    );

    final lastName = last.text.trim();
    final firstName = first.text.trim();
    final groupName = group.text.trim();
    last.dispose();
    first.dispose();
    group.dispose();

    if (ok != true) return;
    if (lastName.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le nom est obligatoire')));
      return;
    }

    final v = _version!;
    final id = DateTime.now().microsecondsSinceEpoch.toString();

    // Sauvegarde de la photo (si la copie vient d'une photo)
    String? photo;
    if (_imagePath != null) {
      try {
        photo = await _store.savePhoto(id, _imagePath!);
      } catch (_) {}
    }

    await _store.add(CopyResult(
      id: id,
      examId: v.examId,
      examTitle: _examTitle,
      versionLabel: v.label,
      lastName: lastName,
      firstName: firstName,
      group: groupName,
      score20: grade.score20,
      correctCount: grade.correctCount,
      total: grade.total,
      createdAt: DateTime.now(),
      marked: [for (final s in _marked) (s.toList()..sort())],
      expected: [for (final q in grade.questions) (q.expected.toList()..sort())],
      imagePath: photo,
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copie enregistrée')));
  }

  // ---------------------------------------------------------------------
  // Correction manuelle
  // ---------------------------------------------------------------------
  void _toggle(int q, String letter) {
    setState(() {
      if (!_marked[q].add(letter)) _marked[q].remove(letter);
      _uncertain[q].remove(letter);
      _reviewed.add(q);
    });
  }

  bool _needsReview(int i, QuestionGrade g) =>
      !_reviewed.contains(i) && (_uncertain[i].isNotEmpty || g.multipleMarks);

  // ---------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Corriger une copie')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera),
                label: const Text('Photo'),
              ),
            ),
            
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Galerie'),
              ),
            ),
          ]),
                    const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ManualEntryScreen()),
            ),
            icon: const Icon(Icons.edit),
            label: const Text('Saisie manuelle (secours)'),
          ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          if (_version == null && !_busy) _tips(theme),
          if (_version != null) ..._result(theme),
        ],
      ),
    );
  }

  Widget _tips(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Avant de photographier', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            const Text('Une seule grille par photo, posée à plat.'),
            const Text(
                'Les 4 carrés noirs et le QR code doivent être entièrement visibles.'),
            const Text('Bonne lumière, sans ombre ni reflet, sur un fond uni.'),
            const Text('Les cases cochées doivent être bien noircies.'),
          ],
        ),
      ),
    );
  }

  List<Widget> _result(ThemeData theme) {
    final grade = Grader.grade(_version!, _marked);
    final toReview = <int>[
      for (var i = 0; i < grade.total; i++)
        if (_needsReview(i, grade.questions[i])) i + 1
    ];

    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_examTitle, style: theme.textTheme.titleMedium),
              Text('Version ${_version!.label}'),
              const SizedBox(height: 8),
              Text('${grade.score20.toStringAsFixed(2)} / 20',
                  style: theme.textTheme.displaySmall),
              Text(
                  '${grade.correctCount} bonne(s) réponse(s) sur ${grade.total}'),
              if (toReview.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.orange.shade800),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${toReview.length} question(s) à vérifier : '
                          '${toReview.join(", ")}'),
                    ),
                  ]),
                ),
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
      if (_imagePath != null)
        ExpansionTile(
          title: const Text('Voir la photo'),
          children: [
            SizedBox(
              height: 320,
              child: InteractiveViewer(child: Image.file(File(_imagePath!))),
            ),
          ],
        ),
      const SizedBox(height: 8),
      for (var i = 0; i < grade.total; i++) _questionRow(i, grade.questions[i]),
    ];
  }

  Widget _questionRow(int i, QuestionGrade g) {
    final review = _needsReview(i, g);
    final IconData icon;
    final Color color;
    if (review) {
      icon = Icons.warning_amber_rounded;
      color = Colors.orange.shade800;
    } else if (g.status == AnswerStatus.correct) {
      icon = Icons.check_circle;
      color = Colors.green.shade700;
    } else if (g.status == AnswerStatus.incorrect) {
      icon = Icons.cancel;
      color = Colors.red.shade700;
    } else {
      icon = Icons.remove_circle_outline;
      color = Colors.grey;
    }

    var note = 'Attendu : ${g.expected.join(" + ")}';
    if (g.status == AnswerStatus.blank) note += '  |  sans réponse';
    if (g.multipleMarks) note += '  |  réponses multiples';
    if (_uncertain[i].isNotEmpty) {
      note += '  |  case ambiguë : ${_uncertain[i].join(", ")}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text('${i + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, children: [
                    for (final l in const ['A', 'B', 'C', 'D'])
                      FilterChip(
                        label: Text(l),
                        selected: _marked[i].contains(l),
                        onSelected: (_) => _toggle(i, l),
                        side: _uncertain[i].contains(l)
                            ? BorderSide(
                                color: Colors.orange.shade800, width: 2)
                            : null,
                      ),
                  ]),
                  const SizedBox(height: 4),
                  Text(note, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(
              tooltip: review ? 'Marquer comme vérifiée' : null,
              onPressed:
                  review ? () => setState(() => _reviewed.add(i)) : null,
              icon: Icon(icon, color: color),
            ),
          ],
        ),
      ),
    );
  }
}