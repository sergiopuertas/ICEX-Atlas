import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/shared/widgets/system_nav_inset.dart';

Widget _page(TargetPlatform platform) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600), padding: EdgeInsets.only(top: 24, bottom: 48)),
  child: MaterialApp(
    builder: (_, child) => SystemNavInset(platform: platform, child: child!),
    home: Scaffold(
      appBar: AppBar(title: const Text('Publicar')),
      body: const Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(key: Key('boton'), height: 40, width: 100),
      ),
    ),
  ),
);

void main() {
  testWidgets('Android: lo de abajo queda por encima de los botones del sistema', (t) async {
    await t.pumpWidget(_page(TargetPlatform.android));
    expect(t.getRect(find.byKey(const Key('boton'))).bottom, 600 - 48);
  });

  testWidgets('iOS: sin cambios', (t) async {
    await t.pumpWidget(_page(TargetPlatform.iOS));
    expect(t.getRect(find.byKey(const Key('boton'))).bottom, 600);
  });
}
