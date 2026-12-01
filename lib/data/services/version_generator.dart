import 'dart:math';
import '../models/exam_model.dart';
import '../models/question_model.dart';
import '../models/version_model.dart';

class VersionGenerationException implements Exception {
  final String message;
  VersionGenerationException(this.message);
  @override
  String toString() => message;
}

class VersionGenerator {
  static const _letters = ['A', 'B', 'C', 'D'];
  static const maxVersions = 26; // A..Z

  /// Génère [versionCount] versions.
  /// - Version A : ordre original.
  /// - Versions suivantes : questions et propositions mélangées.
  /// - [questionCount] : si inférieur au total, un sous-ensemble est tiré
  ///   UNE fois, donc toutes les versions ont les mêmes questions.
  /// - [random] : injectable (tests reproductibles avec une seed).
  List<ExamVersion> generate(
    ExamModel exam, {
    required int versionCount,
    int? questionCount,
    Random? random,
  }) {
    final rnd = random ?? Random();
    final total = exam.questions.length;
    final n = questionCount ?? total;

    if (versionCount < 1 || versionCount > maxVersions) {
      throw VersionGenerationException(
          'Le nombre de versions doit être entre 1 et $maxVersions.');
    }
    if (n < 1 || n > total) {
      throw VersionGenerationException(
          'Le nombre de questions doit être entre 1 et $total.');
    }

    final selected = _selectQuestions(exam.questions, n, rnd);
    final versions = <ExamVersion>[];
    final seen = <String>{};

    for (var i = 0; i < versionCount; i++) {
      final label = String.fromCharCode(65 + i);
      ExamVersion? candidate;

      if (i == 0) {
        candidate = _build(exam.id, label, selected, rnd, shuffle: false);
      } else {
        for (var attempt = 0; attempt < 100; attempt++) {
          final c = _build(exam.id, label, selected, rnd, shuffle: true);
          if (!seen.contains(c.signature)) {
            candidate = c;
            break;
          }
        }
      }

      if (candidate == null) {
        throw VersionGenerationException(
            'Impossible de générer $versionCount versions distinctes '
            'avec $n question(s). Réduisez le nombre de versions.');
      }
      seen.add(candidate.signature);
      versions.add(candidate);
    }
    return versions;
  }

  List<QuestionModel> _selectQuestions(
      List<QuestionModel> all, int n, Random rnd) {
    if (n == all.length) return List.of(all);
    final indices = List.generate(all.length, (i) => i)..shuffle(rnd);
    final picked = indices.take(n).toList()..sort(); // garde l'ordre d'origine
    return picked.map((i) => all[i]).toList();
  }

  ExamVersion _build(
    String examId,
    String label,
    List<QuestionModel> source,
    Random rnd, {
    required bool shuffle,
  }) {
    final qs = List.of(source);
    if (shuffle) qs.shuffle(rnd);

    final versionQuestions = qs.map((q) {
      final opts = List.of(q.options);
      if (shuffle) opts.shuffle(rnd);
      return VersionQuestion(
        originalQuestionId: q.id,
        text: q.text,
        options: [
          for (var i = 0; i < opts.length; i++)
            VersionOption(
              letter: _letters[i],
              originalId: opts[i].id,
              text: opts[i].text,
              correct: opts[i].correct, // le flag "correct" suit la proposition
            ),
        ],
      );
    }).toList();

    return ExamVersion(examId: examId, label: label, questions: versionQuestions);
  }
}