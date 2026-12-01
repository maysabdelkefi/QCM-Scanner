import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/exam_model.dart';
import '../models/version_model.dart';

class PdfService {
  Future<pw.ThemeData> _theme() async {
    final base = await PdfGoogleFonts.robotoRegular();
    final bold = await PdfGoogleFonts.robotoBold();
    return pw.ThemeData.withFont(base: base, bold: bold);
  }

  /// Un seul PDF : chaque version commence sur une nouvelle page.
  Future<Uint8List> buildSubjects(
      ExamModel exam, List<ExamVersion> versions) async {
    final doc = pw.Document(theme: await _theme());

    for (final v in versions) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          header: (ctx) => _header(exam, v),
          footer: (ctx) => pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Version ${v.label}  -  page ${ctx.pageNumber}/${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),
          build: (ctx) => [
            _studentInfo(),
            pw.SizedBox(height: 10),
            pw.Text(
              'Reportez vos réponses sur la grille. '
              'Une ou plusieurs réponses peuvent être correctes.',
              style: pw.TextStyle(fontSize: 10, fontStyle: pw.FontStyle.italic),
            ),
            pw.SizedBox(height: 14),
            for (var i = 0; i < v.questions.length; i++)
              _question(i + 1, v.questions[i]),
          ],
        ),
      );
    }
    return doc.save();
  }

  /// Corrigés de toutes les versions.
  Future<Uint8List> buildAnswerKeys(
      ExamModel exam, List<ExamVersion> versions) async {
    final doc = pw.Document(theme: await _theme());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => [
          pw.Text('Corrigés - ${exam.title}',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 16),
          for (final v in versions) ...[
            pw.Text('Version ${v.label}',
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Wrap(
              spacing: 14,
              runSpacing: 5,
              children: [
                for (var i = 0; i < v.answerKey.length; i++)
                  pw.Text('${i + 1}: ${v.answerKey[i].join("+")}'),
              ],
            ),
            pw.SizedBox(height: 18),
          ],
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _header(ExamModel exam, ExamVersion v) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 1)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(exam.title,
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold)),
                if (exam.subject.isNotEmpty)
                  pw.Text(exam.subject, style: const pw.TextStyle(fontSize: 11)),
              ],
            ),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1.5),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text('Version ${v.label}',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  pw.Widget _studentInfo() {
    pw.Widget line(String label) => pw.Row(children: [
          pw.Text(label),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Container(
              height: 14,
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(width: 0.6)),
              ),
            ),
          ),
        ]);

    return pw.Column(children: [
      line('Nom et prénom :'),
      pw.SizedBox(height: 8),
      pw.Row(children: [
        pw.Expanded(child: line('Classe / groupe :')),
        pw.SizedBox(width: 20),
        pw.Expanded(child: line('Date :')),
      ]),
    ]);
  }

  pw.Widget _question(int n, VersionQuestion q) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$n. ${q.text}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          for (final o in q.options)
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 14, top: 2),
              child: pw.Text('${o.letter})  ${o.text}'),
            ),
        ],
      ),
    );
  }
}