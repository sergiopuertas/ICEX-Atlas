import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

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

/// Recorte del avatar: [side] px de la imagen alrededor de [center], con la imagen girada
/// [degrees] en sentido horario (girar 90° y enderezar del editor).
@immutable
class AvatarCrop {
  const AvatarCrop({required this.center, required this.side, this.degrees = 0});

  final Offset center;
  final double side;
  final double degrees;
}

/// Aplica [crop] a [bytes] (ya normalizada) y devuelve un JPEG cuadrado de [side] px.
Future<Uint8List> cropAvatar(Uint8List bytes, AvatarCrop crop, {int side = kAvatarSide}) =>
    compute(_cropAvatar, (bytes, crop, side));

Uint8List _cropAvatar((Uint8List, AvatarCrop, int) args) {
  final (bytes, crop, side) = args;
  var image = _decode(bytes);
  final w = image.width;
  final h = image.height;
  var center = crop.center;
  final deg = crop.degrees % 360;
  if (deg != 0) {
    // Girar alrededor del centro: el lienzo crece y el centro de la imagen pasa a su centro.
    final r = deg * math.pi / 180;
    final rel = center - Offset(w / 2, h / 2);
    image = deg % 90 == 0
        ? img.copyRotate(image, angle: deg)
        : img.copyRotate(image, angle: deg, interpolation: img.Interpolation.linear);
    center =
        Offset(image.width / 2, image.height / 2) +
        Offset(
          rel.dx * math.cos(r) - rel.dy * math.sin(r),
          rel.dx * math.sin(r) + rel.dy * math.cos(r),
        );
  }
  final rect = Rect.fromCenter(center: center, width: crop.side, height: crop.side);
  return _cropImage(image, rect, side);
}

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
  return _cropImage(_decode(bytes), rect, side);
}

Uint8List _cropImage(img.Image image, Rect rect, int side) {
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
