import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../models/exam_model.dart';

class JsonImportService {
  /// Ouvre le sélecteur de fichier et retourne l'examen, ou null si annulé.
Future<ExamModel?> pickAndParse() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
  );
  if (files == null || files.isEmpty || files.first.path == null) return null;

  final content = await File(files.first.path!).readAsString();
  return parse(content);
}

  /// Parse une chaîne JSON (testable sans UI).
  ExamModel parse(String content) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      throw ExamFormatException('Le fichier n\'est pas un JSON valide.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw ExamFormatException('Le JSON doit être un objet.');
    }
    return ExamModel.fromJson(decoded);
  }
}