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

  testWidgets('el recortador centra la foto y devuelve un avatar cuadrado', (t) async {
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
    for (var i = 0; i < 50 && find.byType(InteractiveViewer).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    final state = t.state<State<AvatarCropperPage>>(find.byType(AvatarCropperPage));
    // Visor cuadrado sobre una foto 2:1: se ve el cuadrado central de 200×200.
    final rect = (state as dynamic).visibleRect as Rect;
    expect(rect.left, closeTo(100, 0.5));
    expect(rect.top, closeTo(0, 0.5));
    expect(rect.width, closeTo(200, 0.5));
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
