import 'question_model.dart';

class ExamFormatException implements Exception {
  final String message;
  ExamFormatException(this.message);
  @override
  String toString() => message;
}

class ExamModel {
  final String id;
  final String title;
  final String subject;
  final List<QuestionModel> questions;

  const ExamModel({
    required this.id,
    required this.title,
    required this.subject,
    required this.questions,
  });

  factory ExamModel.fromJson(Map<String, dynamic> json) {
    try {
      final exam = ExamModel(
        id: json['id'] as String,
        title: json['title'] as String,
        subject: (json['subject'] as String?) ?? '',
        questions: (json['questions'] as List)
            .map((e) => QuestionModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      exam.validate();
      return exam;
    } on ExamFormatException {
      rethrow;
    } catch (e) {
      throw ExamFormatException('Structure JSON invalide : $e');
    }
  }

  /// Vérifie la validité de l'examen importé.
  void validate() {
    if (title.trim().isEmpty) {
      throw ExamFormatException('Le titre de l\'examen est vide.');
    }
    if (questions.isEmpty) {
      throw ExamFormatException('L\'examen ne contient aucune question.');
    }

    final seenIds = <String>{};
    const expected = ['A', 'B', 'C', 'D'];

    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final n = i + 1;

      if (!seenIds.add(q.id)) {
        throw ExamFormatException('Question $n : identifiant "${q.id}" dupliqué.');
      }
      if (q.text.trim().isEmpty) {
        throw ExamFormatException('Question $n : énoncé vide.');
      }
      if (q.options.length != 4) {
        throw ExamFormatException(
            'Question $n : 4 propositions attendues, ${q.options.length} trouvées.');
      }
      final ids = q.options.map((o) => o.id).toList()..sort();
      if (ids.join() != expected.join()) {
        throw ExamFormatException(
            'Question $n : les propositions doivent être A, B, C et D.');
      }
      if (q.options.any((o) => o.text.trim().isEmpty)) {
        throw ExamFormatException('Question $n : une proposition est vide.');
      }
      if (q.correctIds.isEmpty) {
        throw ExamFormatException('Question $n : aucune bonne réponse définie.');
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subject': subject,
        'questions': questions.map((q) => q.toJson()).toList(),
      };
}