import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcm_scanner/data/models/exam_model.dart';
import 'package:qcm_scanner/data/models/option_model.dart';
import 'package:qcm_scanner/data/models/question_model.dart';
import 'package:qcm_scanner/data/models/version_model.dart';
import 'package:qcm_scanner/data/services/version_generator.dart';

ExamModel makeExam(int n) => ExamModel(
      id: 'e1',
      title: 'Test',
      subject: 'S',
      questions: List.generate(
        n,
        (i) => QuestionModel(
          id: 'q${i + 1}',
          text: 'Question ${i + 1}',
          options: List.generate(
            4,
            (j) => OptionModel(
              id: 'ABCD'[j],
              text: 'q${i + 1}-opt${j + 1}',
              correct: j == i % 4,
            ),
          ),
        ),
      ),
    );

void main() {
  test('examen : aller-retour JSON', () {
    final exam = makeExam(5);
    final copy = ExamModel.fromJson(
        jsonDecode(jsonEncode(exam.toJson())) as Map<String, dynamic>);
    expect(copy.id, exam.id);
    expect(copy.questions.length, 5);
    expect(copy.questions[2].correctIds, exam.questions[2].correctIds);
  });

  test('versions : aller-retour JSON, corrigé identique', () {
    final vs = VersionGenerator()
        .generate(makeExam(10), versionCount: 4, random: Random(7));
    for (final v in vs) {
      final copy = ExamVersion.fromJson(
          jsonDecode(jsonEncode(v.toJson())) as Map<String, dynamic>);
      expect(copy.label, v.label);
      expect(copy.signature, v.signature);
      expect(copy.answerKey, v.answerKey);
    }
  });
}