import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';

/// Editor de la foto de perfil, como el de LinkedIn: encuadrar arrastrando, acercar con los
/// dedos o con la barra de zoom, girar 90° y enderezar unos grados. Devuelve el recorte
/// cuadrado en JPEG o `null` si se cancela.
///
/// Es Flutter puro (sin actividades nativas), así que funciona igual en iOS y Android y se
/// puede probar con tests de widgets.
Future<Uint8List?> showAvatarCropper(BuildContext context, Uint8List normalized) =>
    Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => AvatarCropperPage(normalized)),
    );

/// Zoom máximo sobre el mínimo que cubre el círculo.
const kAvatarMaxZoom = 6.0;

/// Enderezar: hasta 45° a cada lado (más allá se usa «girar 90°»).
const kAvatarMaxStraighten = 45.0;

/// Geometría del encuadre (sin widgets, para poder probarla aparte).
///
/// El visor es un cuadrado de lado [viewport] (px de pantalla). [center] es el punto de la
/// imagen (en sus píxeles) que cae en el centro del visor, [zoom] ≥ 1 es el aumento sobre el
/// mínimo que cubre el visor y [degrees] el giro en sentido horario. En pantalla:
/// `p = centroVisor + k · R(θ) · (q − center)`, con `k = zoom · minScale`.
@immutable
class AvatarFrame {
  const AvatarFrame({
    required this.image,
    required this.viewport,
    required this.center,
    this.zoom = 1,
    this.quarterTurns = 0,
    this.straighten = 0,
  });

  /// Encuadre inicial: centrado, sin zoom ni giro.
  factory AvatarFrame.initial(Size image, double viewport) => AvatarFrame(
    image: image,
    viewport: viewport,
    center: Offset(image.width / 2, image.height / 2),
  );

  final Size image;
  final double viewport;
  final Offset center;
  final double zoom;
  final int quarterTurns;
  final double straighten;

  double get degrees => (quarterTurns % 4) * 90.0 + straighten;
  double get _rad => degrees * math.pi / 180;

  /// Cuánto crece el lado del visor al girarlo (|cos| + |sin|).
  double get _spread => math.cos(_rad).abs() + math.sin(_rad).abs();

  /// Escala mínima (px de pantalla por px de imagen) para que el visor girado quepa en la foto.
  double get minScale => viewport * _spread / math.min(image.width, image.height);

  double get scale => zoom * minScale;

  /// Lado del recorte en píxeles de la imagen.
  double get side => viewport / scale;

  /// Matriz que dibuja la imagen en el visor.
  Matrix4 get matrix => Matrix4.identity()
    ..translateByDouble(viewport / 2, viewport / 2, 0, 1)
    ..rotateZ(_rad)
    ..scaleByDouble(scale, scale, 1, 1)
    ..translateByDouble(-center.dx, -center.dy, 0, 1);

  AvatarFrame copyWith({Offset? center, double? zoom, int? quarterTurns, double? straighten}) =>
      AvatarFrame(
        image: image,
        viewport: viewport,
        center: center ?? this.center,
        zoom: (zoom ?? this.zoom).clamp(1.0, kAvatarMaxZoom),
        quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
        straighten: (straighten ?? this.straighten).clamp(
          -kAvatarMaxStraighten,
          kAvatarMaxStraighten,
        ),
      )._clamped();

  /// Mueve el encuadre según un arrastre de [delta] px de pantalla.
  AvatarFrame pan(Offset delta) {
    final c = math.cos(-_rad);
    final s = math.sin(-_rad);
    final d = Offset(delta.dx * c - delta.dy * s, delta.dx * s + delta.dy * c) / scale;
    return copyWith(center: center - d);
  }

  /// Mantiene el visor (girado) dentro de la foto: nunca quedan esquinas vacías.
  AvatarFrame _clamped() {
    final h = side * _spread / 2;
    double fit(double v, double max) => h * 2 >= max ? max / 2 : v.clamp(h, max - h);
    final c = Offset(fit(center.dx, image.width), fit(center.dy, image.height));
    if (c == center) return this;
    return AvatarFrame(
      image: image,
      viewport: viewport,
      center: c,
      zoom: zoom,
      quarterTurns: quarterTurns,
      straighten: straighten,
    );
  }

  /// Lo que hay que recortar: el centro y el lado en la imagen y el giro.
  AvatarCrop get crop => AvatarCrop(center: center, side: side, degrees: degrees);

  @override
  bool operator ==(Object other) =>
      other is AvatarFrame &&
      other.image == image &&
      other.viewport == viewport &&
      other.center == center &&
      other.zoom == zoom &&
      other.quarterTurns == quarterTurns &&
      other.straighten == straighten;

  @override
  int get hashCode => Object.hash(image, viewport, center, zoom, quarterTurns, straighten);
}

class AvatarCropperPage extends StatefulWidget {
  const AvatarCropperPage(this.bytes, {super.key});

  /// Imagen ya girada según su EXIF ([normalizeImage]).
  final Uint8List bytes;

  @override
  State<AvatarCropperPage> createState() => _AvatarCropperPageState();
}

class _AvatarCropperPageState extends State<AvatarCropperPage> {
  Size? _imageSize;
  AvatarFrame? _frame;
  bool _busy = false;
  double _zoomAtGestureStart = 1;

  /// Encuadre actual (lo leen los tests).
  AvatarFrame? get frame => _frame;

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

  /// Ajusta el encuadre al tamaño del visor (la primera vez o si cambia, p. ej. al girar).
  AvatarFrame _frameFor(double viewport, Size image) {
    final f = _frame;
    if (f != null && f.viewport == viewport) return f;
    // El visor se mide durante el layout: la barra de controles (fuera de este LayoutBuilder)
    // se dibuja en el siguiente frame, ya con el encuadre.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    return _frame = f == null
        ? AvatarFrame.initial(image, viewport)
        : AvatarFrame(
            image: image,
            viewport: viewport,
            center: f.center,
            zoom: f.zoom,
            quarterTurns: f.quarterTurns,
            straighten: f.straighten,
          ).copyWith();
  }

  void _update(AvatarFrame Function(AvatarFrame f) change) {
    final f = _frame;
    if (f == null || _busy) return;
    setState(() => _frame = change(f));
  }

  Future<void> _confirm() async {
    final f = _frame;
    if (f == null) return;
    setState(() => _busy = true);
    try {
      final out = await cropAvatar(widget.bytes, f.crop);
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
                        final viewport = math
                            .max(80, math.min(c.maxWidth, c.maxHeight) - 32)
                            .toDouble();
                        final f = _frameFor(viewport, size);
                        return Center(
                          child: SizedBox.square(
                            key: const Key('crop-viewport'),
                            dimension: viewport,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onScaleStart: (_) => _zoomAtGestureStart = f.zoom,
                              onScaleUpdate: (d) => _update(
                                (f) => f
                                    .copyWith(zoom: _zoomAtGestureStart * d.scale)
                                    .pan(d.focalPointDelta),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRect(
                                    child: OverflowBox(
                                      alignment: Alignment.topLeft,
                                      minWidth: 0,
                                      minHeight: 0,
                                      maxWidth: double.infinity,
                                      maxHeight: double.infinity,
                                      child: Transform(
                                        transform: f.matrix,
                                        child: Image.memory(
                                          widget.bytes,
                                          width: size.width,
                                          height: size.height,
                                          fit: BoxFit.fill,
                                          gaplessPlayback: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const IgnorePointer(child: CustomPaint(painter: _CircleMask())),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (_frame case final f?) _Controls(frame: f, onChange: _update),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            ),
    );
  }
}

/// Barra inferior: zoom, enderezar, girar 90° y restablecer.
class _Controls extends StatelessWidget {
  const _Controls({required this.frame, required this.onChange});

  final AvatarFrame frame;
  final void Function(AvatarFrame Function(AvatarFrame f) change) onChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const white = Colors.white;
    final theme = Theme.of(context).copyWith(
      sliderTheme: SliderTheme.of(context).copyWith(
        activeTrackColor: white,
        inactiveTrackColor: Colors.white24,
        thumbColor: white,
        overlayColor: Colors.white12,
      ),
      iconTheme: const IconThemeData(color: white),
    );
    final label = Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white70);
    return Theme(
      data: theme,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.cropPhotoHint, textAlign: TextAlign.center, style: label),
            Row(
              children: [
                const Icon(Icons.zoom_out, size: 20),
                Expanded(
                  child: Slider(
                    key: const Key('crop-zoom'),
                    value: frame.zoom,
                    min: 1,
                    max: kAvatarMaxZoom,
                    semanticFormatterCallback: (v) => '${l.cropZoom} ${v.toStringAsFixed(1)}×',
                    onChanged: (v) => onChange((f) => f.copyWith(zoom: v)),
                  ),
                ),
                const Icon(Icons.zoom_in, size: 20),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.straighten, size: 20),
                Expanded(
                  child: Slider(
                    key: const Key('crop-straighten'),
                    value: frame.straighten,
                    min: -kAvatarMaxStraighten,
                    max: kAvatarMaxStraighten,
                    divisions: 90,
                    label: '${frame.straighten.round()}°',
                    semanticFormatterCallback: (v) => '${l.cropStraighten} ${v.round()}°',
                    onChanged: (v) => onChange((f) => f.copyWith(straighten: v)),
                  ),
                ),
                SizedBox(width: 40, child: Text('${frame.straighten.round()}°', style: label)),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  key: const Key('crop-rotate'),
                  style: TextButton.styleFrom(foregroundColor: white),
                  onPressed: () => onChange((f) => f.copyWith(quarterTurns: f.quarterTurns + 1)),
                  icon: const Icon(Icons.rotate_right),
                  label: Text(l.cropRotate),
                ),
                TextButton.icon(
                  key: const Key('crop-reset'),
                  style: TextButton.styleFrom(foregroundColor: white),
                  onPressed: () => onChange((f) => AvatarFrame.initial(f.image, f.viewport)),
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l.cropReset),
                ),
              ],
            ),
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
