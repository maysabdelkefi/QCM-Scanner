import 'option_model.dart';

class QuestionModel {
  final String id;
  final String text;
  final List<OptionModel> options;

  const QuestionModel({
    required this.id,
    required this.text,
    required this.options,
  });

  /// Ids des bonnes réponses (ex: ["A"] ou ["A", "C"])
  List<String> get correctIds =>
      options.where((o) => o.correct).map((o) => o.id).toList();

  factory QuestionModel.fromJson(Map<String, dynamic> json) => QuestionModel(
        id: json['id'] as String,
        text: json['text'] as String,
        options: (json['options'] as List)
            .map((e) => OptionModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'options': options.map((o) => o.toJson()).toList(),
      };
}