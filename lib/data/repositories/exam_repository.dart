import 'dart:convert';
import '../db/app_database.dart';
import '../models/exam_model.dart';
import '../models/version_model.dart';

/// Examen sauvegardé + infos d'affichage.
class SavedExam {
  final ExamModel exam;
  final int versionCount;
  final DateTime createdAt;

  const SavedExam({
    required this.exam,
    required this.versionCount,
    required this.createdAt,
  });
}

class ExamRepository {
  final _database = AppDatabase.instance;

  /// Enregistre l'examen. S'il existe déjà avec un contenu différent,
  /// il est mis à jour et ses versions sont supprimées (elles seraient périmées).
  Future<void> saveExam(ExamModel exam) async {
    final db = await _database.db;
    final jsonStr = jsonEncode(exam.toJson());

    await db.transaction((txn) async {
      final rows = await txn.query('exams',
          columns: ['json'], where: 'id = ?', whereArgs: [exam.id]);

      if (rows.isEmpty) {
        await txn.insert('exams', {
          'id': exam.id,
          'title': exam.title,
          'subject': exam.subject,
          'json': jsonStr,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      } else if (rows.first['json'] != jsonStr) {
        await txn.update(
          'exams',
          {'title': exam.title, 'subject': exam.subject, 'json': jsonStr},
          where: 'id = ?',
          whereArgs: [exam.id],
        );
        await txn.delete('versions',
            where: 'exam_id = ?', whereArgs: [exam.id]);
      }
    });
  }

  /// Remplace toutes les versions de l'examen.
  Future<void> saveVersions(String examId, List<ExamVersion> versions) async {
    final db = await _database.db;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      await txn.delete('versions', where: 'exam_id = ?', whereArgs: [examId]);
      for (final v in versions) {
        await txn.insert('versions', {
          'exam_id': examId,
          'label': v.label,
          'question_count': v.questions.length,
          'json': jsonEncode(v.toJson()),
          'created_at': now,
        });
      }
    });
  }

  Future<List<SavedExam>> listExams() async {
    final db = await _database.db;
    final rows = await db.rawQuery('''
      SELECT e.json, e.created_at,
             (SELECT COUNT(*) FROM versions v WHERE v.exam_id = e.id) AS version_count
      FROM exams e
      ORDER BY e.created_at DESC
    ''');

    return rows
        .map((r) => SavedExam(
              exam: ExamModel.fromJson(
                  jsonDecode(r['json'] as String) as Map<String, dynamic>),
              versionCount: r['version_count'] as int,
              createdAt:
                  DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
            ))
        .toList();
  }

  Future<List<ExamVersion>> getVersions(String examId) async {
    final db = await _database.db;
    final rows = await db.query('versions',
        where: 'exam_id = ?', whereArgs: [examId], orderBy: 'label ASC');
    return rows
        .map((r) => ExamVersion.fromJson(
            jsonDecode(r['json'] as String) as Map<String, dynamic>))
        .toList();
  }

  /// Utilisé plus tard par la correction : le QR donne (examId, label).
  Future<ExamVersion?> getVersion(String examId, String label) async {
    final db = await _database.db;
    final rows = await db.query('versions',
        where: 'exam_id = ? AND label = ?', whereArgs: [examId, label]);
    if (rows.isEmpty) return null;
    return ExamVersion.fromJson(
        jsonDecode(rows.first['json'] as String) as Map<String, dynamic>);
  }

  Future<void> deleteExam(String examId) async {
    final db = await _database.db;
    await db.transaction((txn) async {
      await txn.delete('versions', where: 'exam_id = ?', whereArgs: [examId]);
      await txn.delete('exams', where: 'id = ?', whereArgs: [examId]);
    });
  }
}