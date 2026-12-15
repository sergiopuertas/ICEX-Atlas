import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/lifecycle/app_foreground.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/messaging/application/chat_controller.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';

import '../games/fixtures.dart';
import '../helpers/fakes.dart';

/// Al volver a la app (y tras reconectar Realtime) se ponen al día juegos y mensajes sin
/// tener que tocar «actualizar».
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  ProviderContainer container(FakeApiClient api, FakeRealtime rt) {
    final c = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authGatewayProvider.overrideWithValue(FakeAuthGateway(currentUserId: 'u-1')),
        realtimeGatewayProvider.overrideWithValue(rt),
        appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        idGeneratorProvider.overrideWithValue(FakeIds()),
      ],
    );
    addTearDown(c.dispose);
    c.read(sessionControllerProvider);
    return c;
  }

  Future<void> settle() =>
      Future<void>.delayed(realtimeBurstWindow + const Duration(milliseconds: 60));
  int count(FakeApiClient api, String name) => api.calls.where((x) => x.name == name).length;
  void resume(ProviderContainer c) => c.read(appForegroundProvider.notifier).debugResume();

  test('pasatiempos: al volver se piden los de hoy; si ya son de hoy, a medianoche no', () async {
    var fecha = '2026-12-14';
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'games_today': (_) => {...todayJson(), 'fecha': fecha},
    });
    final c = container(api, FakeRealtime());
    await settle();
    expect((await c.read(gamesControllerProvider.future)).fecha, '2026-12-14');
    fecha = '2026-12-15';
    resume(c);
    await settle();
    expect(c.read(gamesControllerProvider).value!.fecha, '2026-12-15');
    final before = count(api, 'games_today');
    await c
        .read(gamesControllerProvider.notifier)
        .refreshIfStale(now: DateTime.utc(2026, 12, 15, 9));
    expect(count(api, 'games_today'), before, reason: 'ya es el día de Madrid');
    await c
        .read(gamesControllerProvider.notifier)
        .refreshIfStale(now: DateTime.utc(2026, 12, 15, 23, 1));
    expect(count(api, 'games_today'), before + 1, reason: 'en Madrid ya es día 16');
  });

  test('conversaciones: se recargan al volver y tras reconectar el canal', () async {
    final rt = FakeRealtime();
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'list_conversations': (_) => {'items': <Object>[]},
      'unread_counts': (_) => {'mensajes': 0, 'notificaciones': 0},
    });
    final c = container(api, rt);
    await settle();
    final sub = c.listen(conversationsControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(conversationsControllerProvider.future);
    expect(count(api, 'list_conversations'), 1);
    resume(c);
    await settle();
    await c.read(conversationsControllerProvider.future);
    expect(count(api, 'list_conversations'), 2);
    rt.users['u-1']!.add(const UserEvent(UserEvent.resubscribed));
    await settle();
    await c.read(conversationsControllerProvider.future);
    expect(count(api, 'list_conversations'), 3);
  });

  test('chat abierto: al volver pide los mensajes posteriores al último', () async {
    const last = '01900000-0000-7000-8000-000000000101';
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'get_conversation': (_) => {
        'id': 'c-1',
        'categoria': 'mentoria',
        'otro': cardJson(id: 'u-2'),
      },
      'get_messages': (p) => {
        'items': p['p_after'] == null
            ? [messageJson(last)]
            : [messageJson('01900000-0000-7000-8000-000000000102', cuerpo: 'Nuevo')],
        'has_more': false,
      },
      'mark_read': (_) => null,
      'unread_counts': (_) => {'mensajes': 0, 'notificaciones': 0},
    });
    final c = container(api, FakeRealtime());
    await settle();
    final p = chatControllerProvider(conversationId: 'c-1');
    final sub = c.listen(p, (_, _) {});
    addTearDown(sub.close);
    expect((await c.read(p.future)).messages, hasLength(1));
    resume(c);
    await settle();
    expect(api.last('get_messages').params['p_after'], last);
    expect(c.read(p).value!.messages.map((m) => m.cuerpo), contains('Nuevo'));
  });
}
