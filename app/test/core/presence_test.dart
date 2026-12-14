import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/presence/presence.dart';

void main() {
  testWidgets('al salir de la app avisa una vez; al volver, heartbeat y contadores al día', (
    t,
  ) async {
    var beats = 0;
    var leaves = 0;
    var resumes = 0;
    final p = Presence(
      () async => beats++,
      () async {},
      leave: () async => leaves++,
      onResume: () async => resumes++,
    )..start();
    await t.pump();
    expect((beats, leaves, resumes), (1, 0, 1));

    p
      ..didChangeAppLifecycleState(AppLifecycleState.inactive)
      ..didChangeAppLifecycleState(AppLifecycleState.hidden)
      ..didChangeAppLifecycleState(AppLifecycleState.paused);
    await t.pump();
    expect(leaves, 1, reason: 'una sola vez aunque pase por varios estados');

    p.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await t.pump();
    expect((beats, resumes), (2, 2));

    p
      ..didChangeAppLifecycleState(AppLifecycleState.inactive)
      ..didChangeAppLifecycleState(AppLifecycleState.resumed);
    await t.pump();
    expect((beats, leaves), (2, 1), reason: 'un diálogo del sistema no cuenta como salir');
    p.stop();
  });
}
