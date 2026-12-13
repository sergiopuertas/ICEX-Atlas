import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';

/// Pantalla para encuadrar la foto de perfil: se arrastra y se pellizca dentro de un círculo,
/// como en las apps de mensajería. Devuelve el recorte cuadrado en JPEG o `null` si se cancela.
///
/// Es Flutter puro (sin actividades nativas), así que funciona igual en iOS y Android y se
/// puede probar con tests de widgets.
Future<Uint8List?> showAvatarCropper(BuildContext context, Uint8List normalized) =>
    Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => AvatarCropperPage(normalized)),
    );

class AvatarCropperPage extends StatefulWidget {
  const AvatarCropperPage(this.bytes, {super.key});

  /// Imagen ya girada según su EXIF ([normalizeImage]).
  final Uint8List bytes;

  @override
  State<AvatarCropperPage> createState() => _AvatarCropperPageState();
}

class _AvatarCropperPageState extends State<AvatarCropperPage> {
  final _transform = TransformationController();
  Size? _imageSize;
  bool _busy = false;

  /// Lado del visor y escala con la que la imagen lo cubre (lado menor = visor).
  double _viewport = 0;
  double _baseScale = 1;

  @override
  void initState() {
    super.initState();
    unawaited(_readSize());
  }

  Future<void> _readSize() async {
    final image = await decodeImageFromList(widget.bytes);
    if (!mounted) return;
    setState(() => _imageSize = Size(image.width.toDouble(), image.height.toDouble()));
    image.dispose();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// Centra la imagen en el visor la primera vez que se conoce su tamaño.
  void _layout(double viewport, Size image) {
    if (viewport == _viewport) return;
    _viewport = viewport;
    _baseScale = viewport / math.min(image.width, image.height);
    final dx = (image.width * _baseScale - viewport) / 2;
    final dy = (image.height * _baseScale - viewport) / 2;
    _transform.value = Matrix4.translationValues(-dx, -dy, 0);
  }

  /// Zona visible del visor, en píxeles de la imagen.
  Rect get visibleRect {
    final m = _transform.value;
    final scale = m.getMaxScaleOnAxis();
    final t = m.getTranslation();
    final k = scale * _baseScale;
    return Rect.fromLTWH(-t.x / k, -t.y / k, _viewport / k, _viewport / k);
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    try {
      final out = await cropSquare(widget.bytes, visibleRect);
      if (mounted) Navigator.of(context).pop(out);
    } on Object {
      if (mounted) setState(() => _busy = false);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = _imageSize;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l.cropPhotoTitle),
        actions: [
          TextButton(
            key: const Key('crop-confirm'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: size == null || _busy ? null : _confirm,
            child: Text(l.usePhoto),
          ),
        ],
      ),
      body: size == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final viewport = math.min(c.maxWidth, c.maxHeight) - 32;
                        _layout(viewport, size);
                        return Center(
                          child: SizedBox.square(
                            dimension: viewport,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRect(
                                  child: InteractiveViewer(
                                    transformationController: _transform,
                                    constrained: false,
                                    maxScale: 6,
                                    child: Image.memory(
                                      widget.bytes,
                                      width: size.width * _baseScale,
                                      height: size.height * _baseScale,
                                      fit: BoxFit.fill,
                                      gaplessPlayback: true,
                                    ),
                                  ),
                                ),
                                const IgnorePointer(child: CustomPaint(painter: _CircleMask())),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l.cropPhotoHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            ),
    );
  }
}

/// Oscurece lo que queda fuera del círculo del avatar.
class _CircleMask extends CustomPainter {
  const _CircleMask();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outside = Path()
      ..addRect(rect)
      ..addOval(rect)
      ..fillType = PathFillType.evenOdd;
    canvas
      ..drawPath(outside, Paint()..color = Colors.black54)
      ..drawOval(
        rect.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white70,
      );
  }

  @override
  bool shouldRepaint(_CircleMask oldDelegate) => false;
}
