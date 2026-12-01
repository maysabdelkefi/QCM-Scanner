import 'package:flutter_test/flutter_test.dart';
import 'package:qcm_scanner/core/grid_layout.dart';

void main() {
  test('6 grilles tiennent dans la page A4', () {
    for (var i = 0; i < GridLayout.gridsPerPage; i++) {
      final o = GridLayout.cellOrigin(i);
      expect(o.x, greaterThanOrEqualTo(GridLayout.pageMargin - 0.01));
      expect(o.y, greaterThanOrEqualTo(GridLayout.pageMargin - 0.01));
      expect(o.x + GridLayout.cellW, lessThanOrEqualTo(GridLayout.pageW));
      expect(o.y + GridLayout.cellH, lessThanOrEqualTo(GridLayout.pageH));
    }
  });

  test('bulles dans la grille, sans chevaucher les marqueurs ni le pied', () {
    const r = GridLayout.bubbleDiameter / 2;
    const half = GridLayout.markerSize / 2;
    for (var n = 1; n <= GridLayout.maxQuestions; n++) {
      final l = GridLayout(n);
      final seen = <String>{};
      for (var q = 0; q < n; q++) {
        for (var o = 0; o < GridLayout.optionCount; o++) {
          final c = l.bubbleCenter(q, o);
          expect(c.x - r, greaterThan(0));
          expect(c.x + r, lessThan(GridLayout.cellW));
          expect(c.y - r, greaterThan(GridLayout.bubblesTop - 1));
          expect(c.y + r, lessThanOrEqualTo(GridLayout.cellH - GridLayout.footerReserve + 0.01));
          for (final m in GridLayout.markerCenters) {
            final overlap = (c.x - m.x).abs() < half + r && (c.y - m.y).abs() < half + r;
            expect(overlap, isFalse);
          }
          expect(seen.add('${c.x.toStringAsFixed(2)},${c.y.toStringAsFixed(2)}'), isTrue);
        }
      }
    }
  });

  test('20 questions : 10 par colonne', () {
    final l = GridLayout(20);
    expect(l.questionsPerColumn, 10);
    expect(l.columnOf(9), 0);
    expect(l.columnOf(10), 1);
    expect(l.rowOf(10), 0);
  });

  test('trop de questions refusé', () {
    expect(() => GridLayout(21), throwsArgumentError);
    expect(() => GridLayout(0), throwsArgumentError);
  });
}