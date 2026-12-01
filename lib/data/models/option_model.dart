class OptionModel {
  final String id; // "A", "B", "C", "D"
  final String text;
  final bool correct;

  const OptionModel({
    required this.id,
    required this.text,
    required this.correct,
  });

  factory OptionModel.fromJson(Map<String, dynamic> json) => OptionModel(
        id: json['id'] as String,
        text: json['text'] as String,
        correct: json['correct'] as bool,
      );

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'correct': correct};
}