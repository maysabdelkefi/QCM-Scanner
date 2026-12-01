import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcm_scanner/data/models/exam_model.dart';
import 'package:qcm_scanner/data/models/option_model.dart';
import 'package:qcm_scanner/data/models/question_model.dart';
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
  final gen = VersionGenerator();
  final exam = makeExam(10);

  test('nombre de versions et labels', () {
    final vs = gen.generate(exam, versionCount: 4, random: Random(1));
    expect(vs.map((v) => v.label).toList(), ['A', 'B', 'C', 'D']);
  });

  test('version A garde l\'ordre original', () {
    final vs = gen.generate(exam, versionCount: 3, random: Random(1));
    expect(vs.first.questions.map((q) => q.originalQuestionId).toList(),
        exam.questions.map((q) => q.id).toList());
  });

  test('mêmes questions dans toutes les versions', () {
    final vs = gen.generate(exam, versionCount: 5, random: Random(2));
    final ref = vs.first.questions.map((q) => q.originalQuestionId).toSet();
    for (final v in vs) {
      expect(v.questions.map((q) => q.originalQuestionId).toSet(), ref);
    }
  });

  test('bonnes réponses conservées après mélange', () {
    final vs = gen.generate(exam, versionCount: 6, random: Random(3));
    for (final v in vs) {
      for (final q in v.questions) {
        final original =
            exam.questions.firstWhere((e) => e.id == q.originalQuestionId);
        final expected =
            original.options.where((o) => o.correct).map((o) => o.text).toSet();
        final actual = q.options.where((o) => o.correct).map((o) => o.text).toSet();
        expect(actual, expected);
        expect(q.options.map((o) => o.letter).toList(), ['A', 'B', 'C', 'D']);
      }
    }
  });

  test('versions toutes distinctes', () {
    final vs = gen.generate(exam, versionCount: 8, random: Random(4));
    expect(vs.map((v) => v.signature).toSet().length, 8);
  });

  test('sous-ensemble de questions', () {
    final vs =
        gen.generate(exam, versionCount: 3, questionCount: 5, random: Random(5));
    final ref = vs.first.questions.map((q) => q.originalQuestionId).toSet();
    expect(ref.length, 5);
    for (final v in vs) {
      expect(v.questions.length, 5);
      expect(v.questions.map((q) => q.originalQuestionId).toSet(), ref);
    }
  });

  test('reproductible avec la même seed', () {
    final a = gen.generate(exam, versionCount: 4, random: Random(42));
    final b = gen.generate(exam, versionCount: 4, random: Random(42));
    expect(a.map((v) => v.signature).toList(), b.map((v) => v.signature).toList());
  });

  test('paramètres invalides', () {
    expect(() => gen.generate(exam, versionCount: 0),
        throwsA(isA<VersionGenerationException>()));
    expect(() => gen.generate(exam, versionCount: 27),
        throwsA(isA<VersionGenerationException>()));
    expect(() => gen.generate(exam, versionCount: 2, questionCount: 11),
        throwsA(isA<VersionGenerationException>()));
  });

  test('impossible de générer trop de versions distinctes', () {
    // 1 question = 24 ordres possibles de propositions, donc 26 versions impossibles
    expect(() => gen.generate(makeExam(1), versionCount: 26),
        throwsA(isA<VersionGenerationException>()));
  });
}