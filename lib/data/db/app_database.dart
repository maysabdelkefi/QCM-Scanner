import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'qcm_scanner.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE exams (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            subject TEXT NOT NULL,
            json TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE versions (
            exam_id TEXT NOT NULL,
            label TEXT NOT NULL,
            question_count INTEGER NOT NULL,
            json TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            PRIMARY KEY (exam_id, label),
            FOREIGN KEY (exam_id) REFERENCES exams(id) ON DELETE CASCADE
          )''');
      },
    );
  }
}