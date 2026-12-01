import '../../core/omr/omr_engine.dart';
import '../models/version_model.dart';

enum AnswerStatus { correct, incorrect, blank }

class QuestionGrade {
  final int number;
  final Set<String> expected;
  final Set<String> marked;
  final AnswerStatus status;

  /// Plusieurs cases cochées alors qu'une seule réponse est attendue.
  final bool multipleMarks;

  const QuestionGrade({
    required this.number,
    required this.expected,
    required this.marked,
    required this.status,
    required this.multipleMarks,
  });
}

class GradeResult {
  final List<QuestionGrade> questions;
  const GradeResult(this.questions);

  int get total => questions.length;
  int get correctCount =>
      questions.where((q) => q.status == AnswerStatus.correct).length;
  double get score20 => total == 0 ? 0 : correctCount * 20 / total;
}

class Grader {
  /// Méthode "tout ou rien" : une question vaut 1 point si l'ensemble des
  /// cases cochées est exactement l'ensemble des bonnes réponses.
  static GradeResult grade(ExamVersion version, List<Set<String>> marked) {
    final out = <QuestionGrade>[];
    for (var i = 0; i < version.questions.length; i++) {
      final expected = version.questions[i].correctLetters.toSet();
      final got = marked[i];
      final AnswerStatus status;
      if (got.isEmpty) {
        status = AnswerStatus.blank;
      } else if (got.length == expected.length && got.containsAll(expected)) {
        status = AnswerStatus.correct;
      } else {
        status = AnswerStatus.incorrect;
      }
      out.add(QuestionGrade(
        number: i + 1,
        expected: expected,
        marked: got,
        status: status,
        multipleMarks: got.length > 1 && expected.length == 1,
      ));
    }
    return GradeResult(out);
  }
}

/// Réponses détectées par l'OMR, avec les cases ambiguës à part.
class DetectedSheet {
  final List<Set<String>> marked;
  final List<Set<String>> uncertain;
  const DetectedSheet(this.marked, this.uncertain);

  factory DetectedSheet.fromFills(List<List<double>> fills) {
    const letters = ['A', 'B', 'C', 'D'];
    final marked = <Set<String>>[];
    final uncertain = <Set<String>>[];
    for (final row in fills) {
      final m = <String>{};
      final u = <String>{};
      for (var o = 0; o < row.length; o++) {
        if (row[o] >= OmrEngine.markedThreshold) {
          m.add(letters[o]);
        } else if (row[o] >= OmrEngine.uncertainThreshold) {
          u.add(letters[o]);
        }
      }
      marked.add(m);
      uncertain.add(u);
    }
    return DetectedSheet(marked, uncertain);
  }
}