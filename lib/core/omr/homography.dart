import '../grid_layout.dart';

/// Transformation projective 2D définie par 4 correspondances de points.
class Homography {
  final List<double> _h; // h0..h7 (h8 = 1)
  Homography._(this._h);

  /// Calcule H tel que H(src[i]) = dst[i].
  factory Homography.fromPoints(List<Pt> src, List<Pt> dst) {
    final a = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final x = src[i].x, y = src[i].y, u = dst[i].x, v = dst[i].y;
      a[2 * i] = [x, y, 1, 0, 0, 0, -u * x, -u * y, u];
      a[2 * i + 1] = [0, 0, 0, x, y, 1, -v * x, -v * y, v];
    }
    // Élimination de Gauss-Jordan avec pivot partiel
    for (var c = 0; c < 8; c++) {
      var p = c;
      for (var r = c + 1; r < 8; r++) {
        if (a[r][c].abs() > a[p][c].abs()) p = r;
      }
      if (a[p][c].abs() < 1e-10) {
        throw ArgumentError('Points dégénérés');
      }
      final tmp = a[c];
      a[c] = a[p];
      a[p] = tmp;
      for (var r = 0; r < 8; r++) {
        if (r == c) continue;
        final f = a[r][c] / a[c][c];
        for (var k = c; k < 9; k++) {
          a[r][k] -= f * a[c][k];
        }
      }
    }
    return Homography._([for (var i = 0; i < 8; i++) a[i][8] / a[i][i]]);
  }

  Pt apply(double x, double y) {
    final d = _h[6] * x + _h[7] * y + 1;
    return (
      x: (_h[0] * x + _h[1] * y + _h[2]) / d,
      y: (_h[3] * x + _h[4] * y + _h[5]) / d,
    );
  }
}