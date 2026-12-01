import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/grid_layout.dart';
import '../models/exam_model.dart';
import '../models/version_model.dart';

class GridPdfService {
  static const _letters = ['A', 'B', 'C', 'D'];

  /// Contenu du QR : protocole | id examen | version | nb de questions
  static String qrData(String examId, String versionLabel, int questionCount) =>
      'QCM1|$examId|$versionLabel|$questionCount';

  /// [pagesPerVersion] pages par version, 6 grilles par page
  /// (donc 6 x pagesPerVersion étudiants par version).
  Future<Uint8List> build(
    ExamModel exam,
    List<ExamVersion> versions, {
    required int pagesPerVersion,
  }) async {
    final base = await PdfGoogleFonts.robotoRegular();
    final bold = await PdfGoogleFonts.robotoBold();
    final doc = pw.Document(
        theme: pw.ThemeData.withFont(base: base, bold: bold));

    for (final v in versions) {
      final layout = GridLayout(v.questions.length);
      final qr = qrData(exam.id, v.label, v.questions.length);

      for (var p = 0; p < pagesPerVersion; p++) {
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.SizedBox(
              width: GridLayout.pageW,
              height: GridLayout.pageH,
              child: pw.Stack(children: [
                for (var i = 0; i < GridLayout.gridsPerPage; i++)
                  pw.Positioned(
                    left: GridLayout.cellOrigin(i).x,
                    top: GridLayout.cellOrigin(i).y,
                    child: _cell(exam, v, layout, qr),
                  ),
              ]),
            ),
          ),
        );
      }
    }
    return doc.save();
  }

  pw.Widget _cell(
      ExamModel exam, ExamVersion v, GridLayout layout, String qr) {
    const cw = GridLayout.cellW;
    const ch = GridLayout.cellH;
    const m = GridLayout.markerSize;
    const inset = GridLayout.markerInset;
    const d = GridLayout.bubbleDiameter;
    const qrLeft = GridLayout.qrLeft;
    const fieldWidth = qrLeft - 16 - 8;
    const rowPitch = GridLayout.rowPitch;

    // Bandes de chaque colonne (x de départ, largeur)
    const bandLeft = [12.0, 140.0];
    const bandWidth = [128.0, 123.0];

    int rowsIn(int c) =>
        math.min(GridLayout.maxQuestions ~/ 2, layout.questionCount - c * 10);

    return pw.SizedBox(
      width: cw,
      height: ch,
      child: pw.Stack(children: [
        // Cadre de découpe
        pw.Positioned(
          left: 0,
          top: 0,
          child: pw.Container(
            width: cw,
            height: ch,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 0.4, color: PdfColors.grey500),
            ),
          ),
        ),

        // 4 marqueurs de calage : carrés NOIRS PLEINS
        for (final pos in [
          (inset, inset),
          (cw - inset - m, inset),
          (inset, ch - inset - m),
          (cw - inset - m, ch - inset - m),
        ])
          pw.Positioned(
            left: pos.$1,
            top: pos.$2,
            child: pw.Container(width: m, height: m, color: PdfColors.black),
          ),

        // Bloc titre (à distance des marqueurs et du QR)
        pw.Positioned(
          left: 28,
          top: 6,
          child: pw.Text('GRILLE DE RÉPONSES – QCM',
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        ),
        pw.Positioned(
          left: 28,
          top: 19,
          child: pw.SizedBox(
            width: 147,
            child: pw.Text(exam.title,
                maxLines: 1, style: const pw.TextStyle(fontSize: 7)),
          ),
        ),
        pw.Positioned(
          left: 28,
          top: 28,
          child: pw.Text('Version ${v.label}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        ),
        pw.Positioned(
          left: 28,
          top: 44,
          child: pw.SizedBox(
            width: 147,
            child: pw.Text(
                'Noircissez la case (pas de croix). Nom en MAJUSCULES.',
                style: const pw.TextStyle(
                    fontSize: 5.5, color: PdfColors.grey700)),
          ),
        ),

        // Champs étudiant
        _field('Nom et prénom :', 16, 54, fieldWidth),
        _field('Classe / Groupe :', 16, 70, fieldWidth),
        _field('Date :', 16, 86, fieldWidth),

        // QR code
        pw.Positioned(
          left: qrLeft,
          top: GridLayout.qrTop,
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: qr,
            width: GridLayout.qrSize,
            height: GridLayout.qrSize,
            drawText: false,
            color: PdfColors.black,
          ),
        ),

        // En-tête du tableau : Q A B C D + trait
        for (var c = 0; c < layout.usedColumns; c++) ...[
          pw.Positioned(
            left: GridLayout.colX0[c],
            top: GridLayout.bubblesTop - 10,
            child: pw.SizedBox(
              width: GridLayout.numberWidth,
              child: pw.Text('Q',
                  textAlign: pw.TextAlign.right,
                  style: const pw.TextStyle(
                      fontSize: 6.5, color: PdfColors.grey700)),
            ),
          ),
          for (var o = 0; o < GridLayout.optionCount; o++)
            pw.Positioned(
              left: GridLayout.colX0[c] +
                  GridLayout.firstOptionOffset +
                  o * GridLayout.optionPitch -
                  5,
              top: GridLayout.bubblesTop - 11,
              child: pw.SizedBox(
                width: 10,
                child: pw.Text(_letters[o],
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                        fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
              ),
            ),
          pw.Positioned(
            left: bandLeft[c],
            top: GridLayout.bubblesTop - 1.5,
            child: pw.Container(
                width: bandWidth[c], height: 0.6, color: PdfColors.black),
          ),
          // Lignes grisées une sur deux (comme le modèle)
          for (var r = 1; r < rowsIn(c); r += 2)
            pw.Positioned(
              left: bandLeft[c],
              top: GridLayout.bubblesTop + 8 + r * rowPitch - rowPitch / 2,
              child: pw.Container(
                  width: bandWidth[c],
                  height: rowPitch,
                  color: PdfColor.fromInt(0xFFECECEC)),
            ),
        ],

        // Numéros + cases carrées
        for (var q = 0; q < layout.questionCount; q++) ...[
          pw.Positioned(
            left: GridLayout.colX0[layout.columnOf(q)],
            top: layout.bubbleCenter(q, 0).y - 5,
            child: pw.SizedBox(
              width: GridLayout.numberWidth,
              child: pw.Text('${q + 1}',
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                      fontSize: 8, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          for (var o = 0; o < GridLayout.optionCount; o++)
            pw.Positioned(
              left: layout.bubbleCenter(q, o).x - d / 2,
              top: layout.bubbleCenter(q, o).y - d / 2,
              child: pw.Container(
                width: d,
                height: d,
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 0.9),
                ),
              ),
            ),
        ],

        // Pied : note + signature (loin des marqueurs du bas)
        _field('Note :', 28, ch - 26, 100, suffix: '/ 20'),
        _field('Signature :', 140, ch - 26, cw - 140 - 34),
      ]),
    );
  }

  pw.Widget _field(String label, double left, double top, double width,
      {String? suffix}) {
    return pw.Positioned(
      left: left,
      top: top,
      child: pw.SizedBox(
        width: width,
        height: 12,
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(label,
                style: pw.TextStyle(
                    fontSize: 8, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(width: 4),
            pw.Expanded(
              child: pw.Container(
                height: 0.6,
                margin: const pw.EdgeInsets.only(bottom: 1),
                color: PdfColors.black,
              ),
            ),
            if (suffix != null) ...[
              pw.SizedBox(width: 3),
              pw.Text(suffix, style: const pw.TextStyle(fontSize: 8)),
            ],
          ],
        ),
      ),
    );
  }
}