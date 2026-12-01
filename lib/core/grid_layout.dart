/// Point 2D (Record Dart)
typedef Pt = ({double x, double y});

class GridLayout {
  // --- Dimensions de la page A4 (en points, 72 dpi) ---
  static const double pageW = 595.28;
  static const double pageH = 841.89;
  static const double pageMargin = 14.0;
  static const int gridsPerPage = 6; // 2 colonnes x 3 lignes

  // --- Dimensions d'une grille individuelle ---
  static const double cellW = 275.0;
  static const double cellH = 268.0; // 3 x 268 + 28 = 832 <= 841.89

  // --- Repères de calage OMR (carrés noirs pleins aux 4 coins) ---
  static const double markerSize = 14.0;
  static const double markerInset = 8.0;

  // --- QR code (repère de la grille) ---
  static const double qrSize = 60.0;
  static const double qrRightInset = 92.0; // bord gauche du QR = cellW - 92
  static const double qrLeft = cellW - qrRightInset;
  static const double qrTop = 24.0;

  // --- Configuration des cases de réponses (carrées, comme le modèle) ---
  static const int maxQuestions = 20;
  static const int optionCount = 4;
  static const double bubbleDiameter = 9.0; // côté de la case
  static const double bubblesTop = 112.0;
  static const double footerReserve = 26.0;

  static const double numberWidth = 14.0;
  static const double firstOptionOffset = 22.0;
  static const double optionPitch = 15.0;
  static const List<double> colX0 = [14.0, 144.0];
  static const double rowPitch = 12.5;

  final int questionCount;

  GridLayout(this.questionCount) {
    if (questionCount < 1 || questionCount > maxQuestions) {
      throw ArgumentError(
        'Nombre de questions invalide: $questionCount (doit être entre 1 et $maxQuestions)',
      );
    }
  }

  int get questionsPerColumn => 10;

  int get usedColumns =>
      (questionCount + questionsPerColumn - 1) ~/ questionsPerColumn;

  int columnOf(int questionIndex) => questionIndex ~/ questionsPerColumn;

  int rowOf(int questionIndex) => questionIndex % questionsPerColumn;

  Pt bubbleCenter(int questionIndex, int optionIndex) {
    final col = columnOf(questionIndex);
    final row = rowOf(questionIndex);
    final cx = colX0[col] + firstOptionOffset + optionIndex * optionPitch;
    final cy = bubblesTop + 8.0 + row * rowPitch;
    return (x: cx, y: cy);
  }

  static Pt cellOrigin(int index) {
    final col = index % 2;
    final row = index ~/ 2;
    const colSpacing = pageW - 2 * pageMargin - 2 * cellW;
    const rowSpacing = (pageH - 2 * pageMargin - 3 * cellH) / 2;
    final x = pageMargin + col * (cellW + colSpacing);
    final y = pageMargin + row * (cellH + rowSpacing);
    return (x: x, y: y);
  }

  static List<Pt> get markerCenters {
    const half = markerSize / 2;
    const x0 = markerInset + half;
    const y0 = markerInset + half;
    const x1 = cellW - markerInset - half;
    const y1 = cellH - markerInset - half;
    return [
      (x: x0, y: y0),
      (x: x1, y: y0),
      (x: x0, y: y1),
      (x: x1, y: y1),
    ];
  }
}