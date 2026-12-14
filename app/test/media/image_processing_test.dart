import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/avatar_cropper.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';
import 'package:image/image.dart' as img;

/// Foto apaisada de [w]×[h]: mitad izquierda roja, mitad derecha azul.
Uint8List _photo(int w, int h, {int orientation = 1}) {
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    p
      ..r = p.x < w / 2 ? 255 : 0
      ..g = 0
      ..b = p.x < w / 2 ? 0 : 255;
  }
  if (orientation != 1) {
    image.exif.imageIfd.orientation = orientation;
  }
  return img.encodeJpg(image);
}

void main() {
  test('normalizeImage aplica la orientación EXIF (foto girada 90°)', () async {
    // Orientación 6: hay que girar 90° en sentido horario para verla bien.
    final out = img.decodeJpg(await normalizeImage(_photo(400, 200, orientation: 6)))!;
    expect((out.width, out.height), (200, 400));
    expect(out.exif.imageIfd.orientation ?? 1, 1);
  });

  test('normalizeImage reduce el lado mayor', () async {
    final out = img.decodeJpg(await normalizeImage(_photo(3000, 1000), maxSide: 1500))!;
    expect((out.width, out.height), (1500, 500));
  });

  test('cropSquare recorta la zona pedida a un cuadrado', () async {
    final out = img.decodeJpg(
      await cropSquare(_photo(400, 200), const Rect.fromLTWH(0, 0, 200, 200), side: 64),
    )!;
    expect((out.width, out.height), (64, 64));
    final p = out.getPixel(32, 32);
    expect(p.r, greaterThan(200)); // la mitad roja
    expect(p.b, lessThan(60));
  });

  group('AvatarFrame (encuadre del editor)', () {
    const image = Size(400, 200);
    final f0 = AvatarFrame.initial(image, 300);

    test('al abrir: centrado y cubriendo el círculo con el lado menor', () {
      expect(f0.center, const Offset(200, 100));
      expect(f0.side, closeTo(200, 0.001));
    });

    test('zoom: el recorte se hace más pequeño y no pasa de los límites', () {
      expect(f0.copyWith(zoom: 2).side, closeTo(100, 0.001));
      expect(f0.copyWith(zoom: 99).zoom, kAvatarMaxZoom);
      expect(f0.copyWith(zoom: 0.1).zoom, 1);
    });

    test('arrastrar no deja esquinas vacías', () {
      // Arrastrar la foto mucho a la derecha = ver su borde izquierdo, sin pasarse.
      expect(f0.pan(const Offset(5000, 0)).center.dx, closeTo(100, 0.001));
      expect(f0.pan(const Offset(-5000, 0)).center.dx, closeTo(300, 0.001));
      // En vertical no hay margen: la foto ya llena el visor.
      expect(f0.pan(const Offset(0, 300)).center.dy, closeTo(100, 0.001));
      // Con zoom 2 sí se puede mover en vertical, 1 px de pantalla = 1/3 px de imagen.
      final z = f0.copyWith(zoom: 2);
      expect(z.pan(const Offset(0, -30)).center.dy, closeTo(110, 0.001));
    });

    test('girar 90° y enderezar', () {
      final r = f0.copyWith(quarterTurns: 1);
      expect(r.degrees, 90);
      expect(r.side, closeTo(200, 0.001));
      expect(f0.copyWith(quarterTurns: 4).quarterTurns, 0);
      // Enderezar 45°: para que el círculo no tenga huecos hay que acercar √2.
      final s = f0.copyWith(straighten: 45);
      expect(s.side, closeTo(200 / math.sqrt2, 0.01));
      expect(f0.copyWith(straighten: 80).straighten, kAvatarMaxStraighten);
      // Girado 90° (horario), arrastrar a la derecha descubre la parte de abajo de la foto.
      final rz = r.copyWith(zoom: 2);
      expect(rz.pan(const Offset(30, 0)).center.dy, closeTo(rz.center.dy + 10, 0.001));
    });
  });

  test('cropAvatar recorta lo que se ve aunque la foto esté girada', () async {
    Future<img.Pixel> middle(AvatarCrop c) async {
      final out = img.decodeJpg(await cropAvatar(_photo(400, 200), c, side: 64))!;
      expect((out.width, out.height), (64, 64));
      return out.getPixel(32, 32);
    }

    for (final deg in [0.0, 90.0, 180.0, 270.0, 30.0, -20.0]) {
      final red = await middle(AvatarCrop(center: const Offset(100, 100), side: 80, degrees: deg));
      expect(red.r, greaterThan(200), reason: 'mitad roja a $deg°');
      final blue = await middle(AvatarCrop(center: const Offset(300, 100), side: 80, degrees: deg));
      expect(blue.b, greaterThan(200), reason: 'mitad azul a $deg°');
    }
    // Girada 90° (horario), la mitad roja (izquierda) queda arriba del recorte.
    final out = img.decodeJpg(
      await cropAvatar(
        _photo(400, 200),
        const AvatarCrop(center: Offset(200, 100), side: 200, degrees: 90),
        side: 64,
      ),
    )!;
    expect(out.getPixel(32, 8).r, greaterThan(200));
    expect(out.getPixel(32, 56).b, greaterThan(200));
  });

  testWidgets('el editor de la foto: encuadra, gira, endereza y devuelve un avatar', (t) async {
    final bytes = _photo(400, 200);
    Uint8List? result;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => result = await showAvatarCropper(c, bytes),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    // La decodificación es real (no avanza con el reloj falso del test).
    for (var i = 0; i < 50 && find.byKey(const Key('crop-viewport')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    final state = t.state<State<AvatarCropperPage>>(find.byType(AvatarCropperPage));
    AvatarFrame frame() => (state as dynamic).frame as AvatarFrame;
    // Visor cuadrado sobre una foto 2:1: se ve el cuadrado central de 200×200.
    expect(frame().center, const Offset(200, 100));
    expect(frame().side, closeTo(200, 0.5));

    // Arrastrar la foto a la derecha muestra más de su parte izquierda.
    await t.drag(find.byKey(const Key('crop-viewport')), const Offset(60, 0));
    await t.pumpAndSettle();
    expect(frame().center.dx, lessThan(200));

    await t.tap(find.byKey(const Key('crop-rotate')));
    await t.pump();
    expect(frame().quarterTurns, 1);
    expect(find.text('Girar 90°'), findsOneWidget);

    await t.drag(find.byKey(const Key('crop-zoom')), const Offset(120, 0));
    await t.pump();
    expect(frame().zoom, greaterThan(1));

    await t.drag(find.byKey(const Key('crop-straighten')), const Offset(40, 0));
    await t.pump();
    expect(frame().straighten, greaterThan(0));

    await t.tap(find.byKey(const Key('crop-reset')));
    await t.pump();
    expect(frame().zoom, 1);
    expect(frame().straighten, 0);
    expect(frame().quarterTurns, 0);
    expect(frame().center, const Offset(200, 100));

    await t.tap(find.byKey(const Key('crop-rotate')));
    await t.pump();
    await t.tap(find.byKey(const Key('crop-confirm')));
    for (var i = 0; i < 100 && result == null; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    final out = img.decodeJpg(result!)!;
    expect((out.width, out.height), (kAvatarSide, kAvatarSide));
  });
}
