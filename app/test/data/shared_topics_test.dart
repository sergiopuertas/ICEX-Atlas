import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';

void main() {
  test('varios oyentes del mismo tema comparten un único canal', () async {
    final shared = SharedTopics();
    var opened = 0;
    var closed = 0;
    late StreamController<int> channel;
    Stream<int> open() {
      opened++;
      channel = StreamController<int>(onCancel: () => closed++);
      return channel.stream;
    }

    final a = <int>[];
    final b = <int>[];
    final subA = shared.share('user:1', open).listen(a.add);
    final subB = shared.share('user:1', open).listen(b.add);
    expect(opened, 1, reason: 'antes: un canal por oyente y se echaban entre ellos');

    channel.add(7);
    await pumpEventQueue();
    expect(a, [7]);
    expect(b, [7]);

    await subA.cancel();
    expect(closed, 0, reason: 'sigue habiendo un oyente');
    await subB.cancel();
    await pumpEventQueue();
    expect(closed, 1, reason: 'el último en irse cierra el canal');
    expect(shared.openCount, 0);

    final subC = shared.share('user:1', open).listen((_) {});
    expect(opened, 2, reason: 'una escucha nueva abre de nuevo el canal');
    await subC.cancel();
  });

  test('temas distintos, canales distintos', () {
    final shared = SharedTopics();
    var opened = 0;
    Stream<int> open() {
      opened++;
      return const Stream<int>.empty();
    }

    shared.share('user:1', open).listen((_) {});
    shared.share('conversation:9', open).listen((_) {});
    expect(opened, 2);
  });
}
