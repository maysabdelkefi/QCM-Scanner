/// Une proposition dans une version : `letter` est la lettre IMPRIMÉE
/// sur la feuille (A-D selon la position après mélange).
class VersionOption {
  final String letter; // position affichée : A, B, C, D
  final String originalId; // id d'origine dans le JSON (traçabilité)
  final String text;
  final bool correct;

  const VersionOption({
    required this.letter,
    required this.originalId,
    required this.text,
    required this.correct,
  });

  factory VersionOption.fromJson(Map<String, dynamic> json) => VersionOption(
        letter: json['letter'] as String,
        originalId: json['originalId'] as String,
        text: json['text'] as String,
        correct: json['correct'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'letter': letter,
        'originalId': originalId,
        'text': text,
        'correct': correct,
      };
}

class VersionQuestion {
  final String originalQuestionId;
  final String text;
  final List<VersionOption> options;

  const VersionQuestion({
    required this.originalQuestionId,
    required this.text,
    required this.options,
  });

  /// Lettres correctes dans CETTE version (ex: ["C"] ou ["A","D"])
  List<String> get correctLetters =>
      options.where((o) => o.correct).map((o) => o.letter).toList();

  factory VersionQuestion.fromJson(Map<String, dynamic> json) =>
      VersionQuestion(
        originalQuestionId: json['originalQuestionId'] as String,
        text: json['text'] as String,
        options: (json['options'] as List)
            .map((e) => VersionOption.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'originalQuestionId': originalQuestionId,
        'text': text,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

class ExamVersion {
  final String examId;
  final String label; // "A", "B", "C"...
  final List<VersionQuestion> questions;

  const ExamVersion({
    required this.examId,
    required this.label,
    required this.questions,
  });

  /// Corrigé : pour chaque position de question, les lettres correctes.
  /// C'est ce que l'OMR comparera avec les cases cochées.
  List<List<String>> get answerKey =>
      questions.map((q) => q.correctLetters).toList();

  /// Empreinte de l'ordre des questions et propositions
  /// (sert à garantir que deux versions sont différentes).
  String get signature => questions
      .map((q) =>
          '${q.originalQuestionId}:${q.options.map((o) => o.originalId).join()}')
      .join('|');

  factory ExamVersion.fromJson(Map<String, dynamic> json) => ExamVersion(
        examId: json['examId'] as String,
        label: json['label'] as String,
        questions: (json['questions'] as List)
            .map((e) => VersionQuestion.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'examId': examId,
        'label': label,
        'questions': questions.map((q) => q.toJson()).toList(),
      };
}