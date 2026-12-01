import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'omr_engine.dart';

class OmrImageLoader {
  /// Charge la photo, applique l'orientation EXIF, réduit à [maxSide] px
  /// et convertit en niveaux de gris.
  static GrayImage loadGray(String path, {int maxSide = 1600}) {
    final bytes = File(path).readAsBytesSync();
    var image = img.decodeImage(bytes);
    if (image == null) {
      throw OmrException('Image illisible. Utilisez une photo JPG ou PNG.');
    }
    image = img.bakeOrientation(image);
    if (image.width > maxSide || image.height > maxSide) {
      image = image.width >= image.height
          ? img.copyResize(image,
              width: maxSide, interpolation: img.Interpolation.average)
          : img.copyResize(image,
              height: maxSide, interpolation: img.Interpolation.average);
    }

    final w = image.width, h = image.height;
    final rgb = image.numChannels >= 3;
    final data = Uint8List(w * h);
    var i = 0;
    for (final p in image) {
      final lum = rgb
          ? 0.299 * p.r + 0.587 * p.g + 0.114 * p.b
          : p.r.toDouble();
      data[i++] = lum.round().clamp(0, 255).toInt();
    }
    return GrayImage(w, h, data);
  }
}