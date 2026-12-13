import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Procesado de imágenes en el dispositivo, antes de subirlas.
///
/// El servidor quita los metadatos EXIF (pueden llevar la ubicación) y con ellos la etiqueta
/// de orientación: una foto de cámara guardada «de lado» con esa etiqueta se veía girada.
/// Por eso aquí se aplica la orientación a los píxeles antes de subir nada. Todo se hace en
/// un isolate para no congelar la interfaz con fotos de 12 MP.

/// Lado máximo de una imagen de publicación.
const kPostImageMaxSide = 2048;

/// Lado del avatar recortado (se muestra como mucho a 96 pt × 3 de densidad ≈ 300 px).
const kAvatarSide = 512;

/// La imagen no se pudo leer (formato no admitido o archivo dañado).
class ImageDecodeException implements Exception {
  const ImageDecodeException();
}

/// Gira la imagen según su EXIF, la reduce para que su lado mayor no pase de [maxSide] y la
/// devuelve como JPEG.
Future<Uint8List> normalizeImage(Uint8List bytes, {int maxSide = kPostImageMaxSide}) =>
    compute(_normalize, (bytes, maxSide));

/// Recorta [rect] (en píxeles de [bytes], ya normalizada) y lo escala a un cuadrado de [side].
Future<Uint8List> cropSquare(Uint8List bytes, Rect rect, {int side = kAvatarSide}) =>
    compute(_crop, (bytes, rect, side));

Uint8List _normalize((Uint8List, int) args) {
  final (bytes, maxSide) = args;
  var image = _decode(bytes);
  if (image.width > maxSide || image.height > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxSide, interpolation: img.Interpolation.average);
  }
  return img.encodeJpg(image, quality: 85);
}

Uint8List _crop((Uint8List, Rect, int) args) {
  final (bytes, rect, side) = args;
  final image = _decode(bytes);
  final x = rect.left.round().clamp(0, image.width - 1);
  final y = rect.top.round().clamp(0, image.height - 1);
  final w = rect.width.round().clamp(1, image.width - x);
  final h = rect.height.round().clamp(1, image.height - y);
  final cropped = img.copyCrop(image, x: x, y: y, width: w, height: h);
  final out = img.copyResize(
    cropped,
    width: side,
    height: side,
    interpolation: img.Interpolation.average,
  );
  return img.encodeJpg(out, quality: 88);
}

img.Image _decode(Uint8List bytes) {
  final image = img.decodeImage(bytes);
  if (image == null) throw const ImageDecodeException();
  // Aplica la etiqueta de orientación a los píxeles (y la quita).
  return img.bakeOrientation(image);
}
