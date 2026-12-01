import 'dart:math' as math;
import 'dart:typed_data';
import 'package:barcode/barcode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qcm_scanner/core/grid_layout.dart';
import 'package:qcm_scanner/core/omr/homography.dart';
import 'package:qcm_scanner/core/omr/omr_engine.dart';
import 'package:qcm_scanner/data/models/version_model.dart';
import 'package:qcm_scanner/data/services/grader.dart';
import 'package:qcm_scanner/data/services/grid_pdf_service.dart';

/// Dessine une "photo" de grille. [corners] = positions dans l'image des
/// marqueurs [haut-gauche, haut-droit, bas-gauche, bas-droit] de la grille.
GrayImage renderPhoto({
  required int n,
  required Map<int, Set<int>> marked,
  required String payload,
  required List<Pt> corners,
  int size = 1000,
}) {
  final layout = GridLayout(n);
  final centers = GridLayout.markerCenters;
  final toGrid = Homography.fromPoints(corners, centers);
  final bars = Barcode.qrCode()
      .make(payload,
          width: GridLayout.qrSize, height: GridLayout.qrSize, drawText: false)
      .whereType<BarcodeBar>()
      .where((b) => b.black)
      .toList();
  final qx = GridLayout.cellW - GridLayout.qrRightInset;
  const qy = GridLayout.qrTop;
  const qs = GridLayout.qrSize;

  bool dark(double gx, double gy) {
    for (final m in centers) {
if ((gx - m.x).abs() <= GridLayout.markerSize / 2 &&
    (gy - m.y).abs() <= GridLayout.markerSize / 2) return true;    }
    if (gx >= qx && gx < qx + qs && gy >= qy && gy < qy + qs) {
      final lx = gx - qx, ly = gy - qy;
      for (final b in bars) {
        if (lx >= b.left &&
            lx < b.left + b.width &&
            ly >= b.top &&
            ly < b.top + b.height) {
          return true;
        }
      }
      return false;
    }
    if (gy > GridLayout.bubblesTop - 8 &&
        gy < GridLayout.cellH - GridLayout.footerReserve) {
      for (var q = 0; q < n; q++) {
        for (var o = 0; o < GridLayout.optionCount; o++) {
          final c = layout.bubbleCenter(q, o);
          final dx = gx - c.x, dy = gy - c.y;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d <= 4.75) {
            final filled = marked[q]?.contains(o) ?? false;
            if (filled || d >= 3.95) return true; // case noircie ou anneau
          }
        }
      }
    }
    return false;
  }

  final data = Uint8List(size * size);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final g = toGrid.apply(x.toDouble(), y.toDouble());
      data[y * size + x] = dark(g.x, g.y) ? 25 : 235;
    }
  }
  return GrayImage(size, size, data);
}

/// Position des 4 marqueurs, avec légère perspective, puis rotation de
/// [rot] x 90° (sens horaire) autour du centre de l'image.
List<Pt> cornersFor(int rot) {
  List<Pt> pts = [
    (x: 120.0, y: 120.0), // haut-gauche
    (x: 860.0, y: 110.0), // haut-droit
    (x: 130.0, y: 850.0), // bas-gauche
    (x: 870.0, y: 860.0), // bas-droit
  ];
  for (var r = 0; r < rot; r++) {
    pts = [for (final p in pts) (x: 1000 - p.y, y: p.x)];
  }
  return pts;
}

ExamVersion makeVersion(List<List<String>> correct) => ExamVersion(
      examId: 'e',
      label: 'A',
      questions: [
        for (var i = 0; i < correct.length; i++)
          VersionQuestion(
            originalQuestionId: 'q$i',
            text: 'Q$i',
            options: [
              for (final l in ['A', 'B', 'C', 'D'])
                VersionOption(
                  letter: l,
                  originalId: l,
                  text: l,
                  correct: correct[i].contains(l),
                ),
            ],
          ),
      ],
    );

void main() {
  const letters = ['A', 'B', 'C', 'D'];

  for (final rot in [0, 1, 2, 3]) {
    test('lecture complète, photo tournée de ${rot * 90} degrés', () {
      final marked = {
        0: {1},
        1: {0, 2},
        4: {3},
        9: {0},
      };
      final photo = renderPhoto(
        n: 10,
        marked: marked,
        payload: GridPdfService.qrData('exam_t', 'B', 10),
        corners: cornersFor(rot),
      );

      final r = OmrEngine.scan(photo);
      expect(r.payload.examId, 'exam_t');
      expect(r.payload.versionLabel, 'B');
      expect(r.payload.questionCount, 10);

      final sheet = DetectedSheet.fromFills(r.fills);
      for (var q = 0; q < 10; q++) {
        final expected = (marked[q] ?? {}).map((o) => letters[o]).toSet();
        expect(sheet.marked[q], expected, reason: 'question ${q + 1}');
        expect(sheet.uncertain[q], isEmpty, reason: 'question ${q + 1}');
      }
    });
  }

  test('QR qui n\'est pas un QCM : erreur claire', () {
    final photo = renderPhoto(
      n: 10,
      marked: {},
      payload: 'bonjour',
      corners: cornersFor(0),
    );
    expect(() => OmrEngine.scan(photo), throwsA(isA<OmrException>()));
  });

  test('payload du QR', () {
    final p = ScanPayload.parse('QCM1|exam_123|C|20')!;
    expect(p.examId, 'exam_123');
    expect(p.versionLabel, 'C');
    expect(p.questionCount, 20);
    expect(ScanPayload.parse('autre chose'), isNull);
    expect(ScanPayload.parse('QCM1|x|A|zero'), isNull);
  });

  test('seuils : cochée / ambiguë / vide', () {
    final s = DetectedSheet.fromFills([
      [0.90, 0.05, 0.30, 0.00]
    ]);
    expect(s.marked[0], {'A'});
    expect(s.uncertain[0], {'C'});
  });

  test('notation : tout ou rien, vide, réponses multiples', () {
    final v = makeVersion([
      ['B'],
      ['A', 'C'],
      ['D'],
      ['A'],
    ]);
    final g = Grader.grade(v, [
      {'B'}, // correct
      {'A', 'C'}, // correct (2 bonnes réponses)
      <String>{}, // sans réponse
      {'A', 'B'}, // réponses multiples
    ]);
    expect(g.questions.map((q) => q.status).toList(), [
      AnswerStatus.correct,
      AnswerStatus.correct,
      AnswerStatus.blank,
      AnswerStatus.incorrect,
    ]);
    expect(g.questions[3].multipleMarks, isTrue);
    expect(g.correctCount, 2);
    expect(g.score20, 10);
  });
}