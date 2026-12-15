import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

/// Acciones del día a día que toda red social tiene: silenciar o bloquear desde el chat,
/// denunciar un mensaje, y borrar o denunciar comentarios.
void main() {
  group('Chat', () {
    testWidgets('silenciar la conversación desde el menú y volver a activarla', (t) async {
      final api = fullDemoApi();
      api.responders['mute_conversation'] = (_) => null;
      await pumpApp(t, appHarness(api), location: '/mensajes/c0');
      await t.tap(find.byKey(const Key('chat-menu')));
      await t.pumpAndSettle();
      expect(find.text('Silenciar avisos'), findsOneWidget);
      await t.tap(find.byKey(const Key('chat-mute')));
      await settleData(t);
      expect(api.last('mute_conversation').params, {'p_conversation': 'c0', 'p_silenciado': true});
      expect(find.textContaining('Conversación silenciada'), findsOneWidget);
      await t.tap(find.byKey(const Key('chat-menu')));
      await t.pumpAndSettle();
      expect(find.text('Activar avisos'), findsOneWidget);
      await t.tap(find.byKey(const Key('chat-mute')));
      await settleData(t);
      expect(api.last('mute_conversation').params['p_silenciado'], false);
    });

    testWidgets('un mensaje recibido se puede denunciar con una pulsación larga', (t) async {
      final api = fullDemoApi();
      api.responders['report'] = (_) => null;
      await pumpApp(t, appHarness(api), location: '/mensajes/c0');
      // Mensaje 6: par, de la otra persona (u-2).
      await t.longPress(find.text('Mensaje 6 de la conversación'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('message-report')));
      await t.pumpAndSettle();
      await t.tap(find.text('Spam').first);
      await settleData(t);
      expect(api.last('report').params['p_target_tipo'], 'mensaje');
      expect(api.last('report').params['p_target_id'], '01900000-0000-7000-8000-000000000106');
    });

    testWidgets('en un mensaje propio la pulsación larga solo copia', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final api = fullDemoApi();
      await pumpApp(t, appHarness(api), location: '/mensajes/c0');
      await t.longPress(find.text('Mensaje 7 de la conversación'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('message-report')), findsNothing);
      expect(copied, 'Mensaje 7 de la conversación');
    });
  });

  group('Comentarios', () {
    testWidgets('borrar un comentario propio', (t) async {
      final api = fullDemoApi();
      api.responders['get_comments'] = (_) => {
        'items': [
          {
            'id': 'k-mio',
            'post_id': 'p0',
            'texto': 'Este lo escribí yo',
            'created_at': '2026-11-16T12:00:00Z',
            'autor': cardJson(),
          },
        ],
      };
      api.responders['delete_comment'] = (_) => null;
      await pumpApp(t, appHarness(api), location: '/post/p0');
      await t.longPress(find.text('Este lo escribí yo'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('comment-report')), findsNothing);
      await t.tap(find.byKey(const Key('comment-delete')));
      await settleData(t);
      expect(api.last('delete_comment').params, {'p_id': 'k-mio'});
      expect(find.text('Este lo escribí yo'), findsNothing);
      expect(find.text('Comentario eliminado'), findsOneWidget);
    });

    testWidgets('el comentario de otra persona se denuncia, no se borra', (t) async {
      final api = fullDemoApi();
      api.responders['report'] = (_) => null;
      await pumpApp(t, appHarness(api), location: '/post/p0');
      await t.longPress(find.text('¡Enhorabuena! Escríbeme cuando llegues a Madrid.'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('comment-delete')), findsNothing);
      await t.tap(find.byKey(const Key('comment-report')));
      await t.pumpAndSettle();
      await t.tap(find.text('Spam').first);
      await settleData(t);
      expect(api.last('report').params['p_target_tipo'], 'comentario');
      expect(api.last('report').params['p_target_id'], 'k1');
    });
  });
}
