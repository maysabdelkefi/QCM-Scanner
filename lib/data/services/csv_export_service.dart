import '../models/copy_result.dart';

class CsvExportService {
  static String escape(String v) {
    if (v.contains(',') ||
        v.contains(';') ||
        v.contains('"') ||
        v.contains('\n')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  /// rows[0] = en-têtes. Séparateur ";" et BOM pour qu'Excel ouvre bien les accents.
  static String build(List<List<String>> rows) {
    final body = rows.map((r) => r.map(escape).join(';')).join('\r\n');
    return '\uFEFF$body';
  }

  static String buildResults(List<CopyResult> list) {
    final rows = <List<String>>[
      [
        'Nom',
        'Prénom',
        'Groupe',
        'Examen',
        'Version',
        'Bonnes réponses',
        'Total',
        'Note /20',
        'Date'
      ],
      for (final r in list)
        [
          r.lastName,
          r.firstName,
          r.group,
          r.examTitle,
          r.versionLabel,
          '${r.correctCount}',
          '${r.total}',
          r.score20.toStringAsFixed(2).replaceAll('.', ','),
          r.createdAt.toString().substring(0, 16),
        ],
    ];
    return build(rows);
  }
}