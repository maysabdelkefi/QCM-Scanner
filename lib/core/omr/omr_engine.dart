import 'dart:math' as math;
import 'dart:typed_data';
import 'package:zxing2/qrcode.dart';
import '../grid_layout.dart';
import 'homography.dart';

class OmrException implements Exception {
  final String message;
  OmrException(this.message);
  @override
  String toString() => message;
}

/// Image en niveaux de gris (0 = noir, 255 = blanc).
class GrayImage {
  final int width;
  final int height;
  final Uint8List data;
  GrayImage(this.width, this.height, this.data);

  /// Niveau de gris interpolé (bilinéaire). Hors image : blanc.
  double sample(double x, double y) {
    if (x < 0 || y < 0 || x > width - 1 || y > height - 1) return 255;
    final x0 = x.floor(), y0 = y.floor();
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final fx = x - x0, fy = y - y0;
    final a = data[y0 * width + x0], b = data[y0 * width + x1];
    final c = data[y1 * width + x0], d = data[y1 * width + x1];
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
  }
}

/// Contenu du QR : QCM1|examId|version|nombreDeQuestions
class ScanPayload {
  final String examId;
  final String versionLabel;
  final int questionCount;
  const ScanPayload(this.examId, this.versionLabel, this.questionCount);

  static ScanPayload? parse(String text) {
    final parts = text.split('|');
    if (parts.length < 4 || parts.first != 'QCM1') return null;
    final n = int.tryParse(parts.last);
    if (n == null || n < 1) return null;
    final label = parts[parts.length - 2];
    final examId = parts.sublist(1, parts.length - 2).join('|');
    if (label.isEmpty || examId.isEmpty) return null;
    return ScanPayload(examId, label, n);
  }
}

class ScanResult {
  final ScanPayload payload;

  /// fills[question][option] = part de pixels noirs dans la bulle (0..1)
  final List<List<double>> fills;
  const ScanResult(this.payload, this.fills);
}

class _Blob {
  final double cx, cy, side;
  const _Blob(this.cx, this.cy, this.side);
}

class OmrEngine {
  /// Au-dessus : case cochée. Entre les deux : ambiguë (à vérifier).
  static const double markedThreshold = 0.45;
  static const double uncertainThreshold = 0.20;

  /// Un pixel est "noir" s'il est 18 % plus sombre que la moyenne locale.
  static const double _darkRatio = 0.18;

  /// Pipeline complet : marqueurs -> orientation + QR -> bulles.
  static ScanResult scan(GrayImage gray) {
    final bin = _binarize(gray);
    final blobs = _findBlobs(bin, gray.width, gray.height);
    final corners = _pickCorners(blobs); // sens horaire, début arbitraire

    // On ne sait pas quel coin est le haut-droit de la grille (photo tournée).
    // On teste les 4 hypothèses : seule la bonne donne un QR lisible.
    for (var k = 0; k < 4; k++) {
      final tr = corners[k];
      final br = corners[(k + 1) % 4];
      final bl = corners[(k + 2) % 4];
      final tl = corners[(k + 3) % 4];

      final Homography h;
      try {
        h = Homography.fromPoints(GridLayout.markerCenters, [tl, tr, bl, br]);
      } on ArgumentError {
        continue;
      }

      final text = _decodeQr(_qrPatch(gray, h));
      final payload = text == null ? null : ScanPayload.parse(text);
      if (payload == null) continue;

      final GridLayout layout;
      try {
        layout = GridLayout(payload.questionCount);
      } on ArgumentError {
        throw OmrException('QR invalide : nombre de questions non supporté.');
      }

      final scale = _scale(tl, tr, bl, br);
      final fills =
          _readBubbles(bin, gray.width, gray.height, h, layout, scale);
      return ScanResult(payload, fills);
    }
        throw OmrException(
        'QR illisible | carrés=${blobs.length} | image=${gray.width}x${gray.height} | coins='
        '${corners.map((p) => "(${p.x.round()},${p.y.round()})").join(" ")}');
  }

  // ---------------------------------------------------------------------
  // 1. Binarisation adaptative (Bradley-Roth, image intégrale)
  // ---------------------------------------------------------------------
  static Uint8List _binarize(GrayImage g) {
    final w = g.width, h = g.height;
    final stride = w + 1;
    final integral = Float64List(stride * (h + 1));
    for (var y = 0; y < h; y++) {
      double rowSum = 0;
      for (var x = 0; x < w; x++) {
        rowSum += g.data[y * w + x];
        integral[(y + 1) * stride + (x + 1)] =
            integral[y * stride + (x + 1)] + rowSum;
      }
    }
    final half = math.max(8, math.max(w, h) ~/ 16);
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - half), y1 = math.min(h - 1, y + half);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - half), x1 = math.min(w - 1, x + half);
        final count = (x1 - x0 + 1) * (y1 - y0 + 1);
        final sum = integral[(y1 + 1) * stride + (x1 + 1)] -
            integral[y0 * stride + (x1 + 1)] -
            integral[(y1 + 1) * stride + x0] +
            integral[y0 * stride + x0];
        if (g.data[y * w + x] * count < sum * (1 - _darkRatio)) {
          out[y * w + x] = 1;
        }
      }
    }
    return out;
  }

  // ---------------------------------------------------------------------
  // 2. Composantes connexes : candidats "carré noir plein"
  //    Critère invariant à la rotation : solidité = aire / (12 x variance).
  //    Carré ou disque plein ~ 1, anneau (bulle vide) et texte << 1.
  // ---------------------------------------------------------------------
  static List<_Blob> _findBlobs(Uint8List bin, int w, int h) {
    final work = Uint8List.fromList(bin);
    final stack = Int32List(w * h);
    final minDim = math.min(w, h);
    final minSide = 0.010 * minDim;
    final maxSide = 0.07 * minDim;
    final out = <_Blob>[];

    for (var start = 0; start < work.length; start++) {
      if (work[start] != 1) continue;
      var sp = 0;
      stack[sp++] = start;
      work[start] = 2;
      double n = 0, sx = 0, sy = 0, sxx = 0, syy = 0, sxy = 0;

      while (sp > 0) {
        final p = stack[--sp];
        final x = p % w;
        final y = p ~/ w;
        n++;
        sx += x;
        sy += y;
        sxx += x * x;
        syy += y * y;
        sxy += x * y;
        if (x > 0 && work[p - 1] == 1) {
          work[p - 1] = 2;
          stack[sp++] = p - 1;
        }
        if (x < w - 1 && work[p + 1] == 1) {
          work[p + 1] = 2;
          stack[sp++] = p + 1;
        }
        if (y > 0 && work[p - w] == 1) {
          work[p - w] = 2;
          stack[sp++] = p - w;
        }
        if (y < h - 1 && work[p + w] == 1) {
          work[p + w] = 2;
          stack[sp++] = p + w;
        }
      }

      if (n < 25) continue;
      final side = math.sqrt(n);
      if (side < minSide || side > maxSide) continue;

      final cx = sx / n, cy = sy / n;
      final vxx = sxx / n - cx * cx;
      final vyy = syy / n - cy * cy;
      final vxy = sxy / n - cx * cy;
      final tr = vxx + vyy;
      final disc =
          math.sqrt(math.max(0.0, tr * tr / 4 - (vxx * vyy - vxy * vxy)));
      final l1 = tr / 2 + disc;
      final l2 = tr / 2 - disc;
      if (l2 <= 1e-9) continue;

      final solidity = n / (6 * tr);
      if (solidity < 0.75 || solidity > 1.35) continue;
      if (l1 / l2 > 1.7) continue;

      out.add(_Blob(cx, cy, side));
    }
    return out;
  }

  // ---------------------------------------------------------------------
  // 3. Les 4 marqueurs = quadrilatère de plus grande aire parmi les
  //    candidats (tous les autres candidats sont à l'intérieur).
  // ---------------------------------------------------------------------
  static List<Pt> _pickCorners(List<_Blob> blobs) {
    const missing = 'Les 4 carrés noirs de la grille sont introuvables. '
        'Cadrez toute la grille, bien éclairée, sur un fond uni.';
    if (blobs.length < 4) throw OmrException(missing);
    final hull = _hull(blobs);
    if (hull.length < 4 || hull.length > 30) throw OmrException(missing);

    List<_Blob>? best;
    var bestArea = 0.0;
    final m = hull.length;
    for (var i = 0; i < m - 3; i++) {
      for (var j = i + 1; j < m - 2; j++) {
        for (var k = j + 1; k < m - 1; k++) {
          for (var l = k + 1; l < m; l++) {
            final quad = [hull[i], hull[j], hull[k], hull[l]];
            final a = _area(quad).abs();
            if (a > bestArea) {
              bestArea = a;
              best = quad;
            }
          }
        }
      }
    }
    if (best == null) throw OmrException(missing);

    var quad = best;
    if (_area(quad) < 0) quad = quad.reversed.toList(); // sens horaire visuel

    final sizes = [for (final b in quad) b.side]..sort();
    if (sizes.last / sizes.first > 1.8) {
      throw OmrException('Marqueurs incohérents : reprenez la photo plus à plat.');
    }
    final pts = [for (final b in quad) (x: b.cx, y: b.cy)];
    final lens = [
      for (var i = 0; i < 4; i++) _dist(pts[i], pts[(i + 1) % 4])
    ]..sort();
    if (lens.last / lens.first > 2.2) {
      throw OmrException('Grille trop déformée : reprenez la photo plus à plat.');
    }
    return pts;
  }

  static double _dist(Pt a, Pt b) {
    final dx = a.x - b.x, dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Aire signée (formule du lacet). Positive = TL, TR, BR, BL à l'écran.
  static double _area(List<_Blob> q) {
    double s = 0;
    for (var i = 0; i < q.length; i++) {
      final a = q[i], b = q[(i + 1) % q.length];
      s += a.cx * b.cy - b.cx * a.cy;
    }
    return s / 2;
  }

  static List<_Blob> _hull(List<_Blob> pts) {
    final p = List.of(pts)
      ..sort((a, b) => a.cx != b.cx ? a.cx.compareTo(b.cx) : a.cy.compareTo(b.cy));
    double cross(_Blob o, _Blob a, _Blob b) =>
        (a.cx - o.cx) * (b.cy - o.cy) - (a.cy - o.cy) * (b.cx - o.cx);

    final lower = <_Blob>[];
    for (final q in p) {
      while (lower.length >= 2 &&
          cross(lower[lower.length - 2], lower.last, q) <= 0) {
        lower.removeLast();
      }
      lower.add(q);
    }
    final upper = <_Blob>[];
    for (final q in p.reversed) {
      while (upper.length >= 2 &&
          cross(upper[upper.length - 2], upper.last, q) <= 0) {
        upper.removeLast();
      }
      upper.add(q);
    }
    lower.removeLast();
    upper.removeLast();
    return [...lower, ...upper];
  }

  // ---------------------------------------------------------------------
  // 4. QR : on redresse la zone du QR en carré (4 px/pt) puis zxing2
  // ---------------------------------------------------------------------
  static GrayImage _qrPatch(GrayImage g, Homography h) {
    const ppp = 4.0;
    const margin = 6.0;
    final left = GridLayout.cellW - GridLayout.qrRightInset - margin;
    const top = GridLayout.qrTop - margin;
    const size = GridLayout.qrSize + 2 * margin;
    final n = (size * ppp).round();
    final out = Uint8List(n * n);
    for (var v = 0; v < n; v++) {
      for (var u = 0; u < n; u++) {
        final p = h.apply(left + u / ppp, top + v / ppp);
out[v * n + u] = (g.sample(p.x, p.y).round().clamp(0, 255) as num).toInt();
      }
    }
    return GrayImage(n, n, out);
  }

  static String? _decodeQr(GrayImage patch) {
    try {
      final px = Int32List(patch.width * patch.height);
      for (var i = 0; i < px.length; i++) {
        final v = patch.data[i];
        px[i] = 0xFF000000 | (v << 16) | (v << 8) | v;
      }
      final source = RGBLuminanceSource(patch.width, patch.height, px);
      final bitmap = BinaryBitmap(HybridBinarizer(source));
      return QRCodeReader().decode(bitmap).text;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------
  // 5. Lecture des bulles
  // ---------------------------------------------------------------------
  static double _scale(Pt tl, Pt tr, Pt bl, Pt br) {
    final m = GridLayout.markerCenters;
    final gw = m[1].x - m[0].x;
    final gh = m[2].y - m[0].y;
    return (_dist(tl, tr) / gw +
            _dist(bl, br) / gw +
            _dist(tl, bl) / gh +
            _dist(tr, br) / gh) /
        4;
  }

  static List<List<double>> _readBubbles(Uint8List bin, int w, int h,
      Homography hom, GridLayout layout, double scale) {
    // Disque intérieur (60 % du rayon) : évite l'anneau imprimé
    final r = GridLayout.bubbleDiameter / 2 * 0.6 * scale;
    final fills = <List<double>>[];
    for (var q = 0; q < layout.questionCount; q++) {
      final row = <double>[];
      for (var o = 0; o < GridLayout.optionCount; o++) {
        final c = layout.bubbleCenter(q, o);
        final p = hom.apply(c.x, c.y);
        row.add(_darkFraction(bin, w, h, p.x, p.y, r));
      }
      fills.add(row);
    }
    return fills;
  }

  static double _darkFraction(
      Uint8List bin, int w, int h, double cx, double cy, double r) {
    final x0 = (cx - r).floor(), x1 = (cx + r).ceil();
    final y0 = (cy - r).floor(), y1 = (cy + r).ceil();
    final r2 = r * r;
    var total = 0, dark = 0;
    for (var y = y0; y <= y1; y++) {
      if (y < 0 || y >= h) continue;
      for (var x = x0; x <= x1; x++) {
        if (x < 0 || x >= w) continue;
        final dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy > r2) continue;
        total++;
        if (bin[y * w + x] == 1) dark++;
      }
    }
    return total == 0 ? 0 : dark / total;
  }
}