import 'package:flutter_test/flutter_test.dart';
import 'package:qcm_scanner/data/models/exam_model.dart';
import 'package:qcm_scanner/data/services/json_import_service.dart';

const validJson = '''
{
  "id": "exam_001", "title": "Examen Java", "subject": "POO",
  "questions": [{
    "id": "q1", "text": "Mot-clé pour une classe ?",
    "options": [
      {"id": "A", "text": "class", "correct": true},
      {"id": "B", "text": "def", "correct": false},
      {"id": "C", "text": "func", "correct": false},
      {"id": "D", "text": "fn", "correct": false}
    ]
  }]
}''';

void main() {
  final service = JsonImportService();

  test('JSON valide', () {
    final exam = service.parse(validJson);
    expect(exam.questions.length, 1);
    expect(exam.questions.first.correctIds, ['A']);
  });

  test('JSON mal formé', () {
    expect(() => service.parse('{ pas du json'),
        throwsA(isA<ExamFormatException>()));
  });

  test('Aucune bonne réponse', () {
    final bad = validJson.replaceFirst('"correct": true', '"correct": false');
    expect(() => service.parse(bad), throwsA(isA<ExamFormatException>()));
  });
}