import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/feed/application/post_lists.dart';
import 'package:icex_atlas/features/messaging/application/chat_controller.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';
import 'package:icex_atlas/features/messaging/domain/messaging.dart';
import 'package:icex_atlas/features/notifications/presentation/notifications_page.dart';

import '../helpers/fakes.dart';

/// Listas por lotes: se llega a todo, sin repetidos, sin peticiones de más y sin perder el
/// sitio cuando llega algo nuevo.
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

  group('PageLoader', () {
    test('una petición a la vez y, tras un fallo, una pausa antes de reintentar', () async {
      var now = DateTime(2027);
      var calls = 0;
      final loader = PageLoader(now: () => now);
      Future<void> ok() async => calls++;
      await Future.wait([loader.run(ok), loader.run(ok), loader.run(ok)]);
      expect(calls, 1);
      await loader.run(() async => throw const NetworkFailure());
      await loader.run(ok);
      expect(calls, 1, reason: 'acaba de fallar');
      now = now.add(PageLoader.retryCooldown);
      await loader.run(ok);
      expect(calls, 2);
    });
  });

  group('chats', () {
    // Servidor con [n] chats, del más reciente al más antiguo, paginado como el de verdad.
    late List<Map<String, dynamic>> chats;
    Map<String, dynamic> chat(int i, {DateTime? at}) => {
      'id': 'c${i.toString().padLeft(3, '0')}',
      'categoria': 'networking',
      'ultimo_mensaje_en': (at ?? DateTime.utc(2027).subtract(Duration(hours: i)))
          .toIso8601String(),
      'otro': cardJson(id: 'u-c$i', nombre: 'Contacto $i'),
    };
    FakeApiClient api() => FakeApiClient({
      'me': (_) => meJson(),
      'unread_counts': (_) => {'mensajes': 0, 'notificaciones': 0},
      'list_conversations': (p) {
        final from = p['p_cursor'] == null
            ? 0
            : chats.indexWhere((c) => c['id'] == p['p_cursor']) + 1;
        final limit = p['p_limit'] as int;
        final page = chats.skip(from).take(limit).toList();
        return {
          'items': page,
          'total': p['p_cursor'] == null ? chats.length : null,
          'next_cursor': page.length == limit ? page.last['id'] : null,
        };
      },
    });
    setUp(() => chats = [for (var i = 0; i < 145; i++) chat(i)]);

    Future<(ProviderContainer, ConversationsController)> open(
      FakeApiClient a,
      FakeRealtime rt,
    ) async {
      final c = container(a, rt);
      await Future<void>.delayed(Duration.zero);
      addTearDown(c.listen(conversationsControllerProvider, (_, _) {}).close);
      await c.read(conversationsControllerProvider.future);
      return (c, c.read(conversationsControllerProvider.notifier));
    }

    ConversationsState state(ProviderContainer c) => c.read(conversationsControllerProvider).value!;

    test('se llega a todos, no solo a los 30 primeros, y el total es el real', () async {
      final a = api();
      final (c, list) = await open(a, FakeRealtime());
      expect(state(c).items, hasLength(30));
      expect(state(c).total, 145);
      while (state(c).hasMore) {
        await list.loadMore();
      }
      expect(state(c).items.map((x) => x.id).toSet(), hasLength(145));
      expect(state(c).total, 145);
      final before = count(a, 'list_conversations');
      await list.loadMore();
      expect(count(a, 'list_conversations'), before, reason: 'no hay más');
    });

    test('un mensaje nuevo sube su chat y no devuelve la lista al principio', () async {
      final a = api();
      final rt = FakeRealtime();
      final (c, list) = await open(a, rt);
      for (var i = 0; i < 4; i++) {
        await list.loadMore();
      }
      expect(state(c).items, hasLength(145));
      // Escriben en el chat 120, que está por debajo del lote que se vuelve a pedir (100).
      chats
        ..removeAt(120)
        ..insert(0, chat(120, at: DateTime.utc(2027, 1, 2)));
      final before = count(a, 'list_conversations');
      rt.users['u-1']!.add(const UserEvent('conversation', {'conversation_id': 'c120'}));
      await settle();
      await c.read(conversationsControllerProvider.future);
      expect(count(a, 'list_conversations'), before + 1, reason: 'una sola petición');
      expect(state(c).items.first.id, 'c120');
      expect(state(c).items.map((x) => x.id).toList(), [for (final x in chats) x['id']]);
    });

    test('tras recargar a medias, la página siguiente continúa donde tocaba', () async {
      final rt = FakeRealtime();
      final (c, list) = await open(api(), rt);
      await list.loadMore();
      chats.insert(0, chat(900, at: DateTime.utc(2027, 1, 3)));
      rt.users['u-1']!.add(const UserEvent('conversation', {'conversation_id': 'c900'}));
      await settle();
      await c.read(conversationsControllerProvider.future);
      while (state(c).hasMore) {
        await list.loadMore();
      }
      expect(state(c).items.map((x) => x.id).toList(), [for (final x in chats) x['id']]);
    });
  });

  group('mensajes al reconectar', () {
    String id(int i) => '01900000-0000-7000-8000-${i.toString().padLeft(12, '0')}';

    Future<(ProviderContainer, FakeApiClient, void Function(int))> open() async {
      var last = 10;
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'unread_counts': (_) => {'mensajes': 0, 'notificaciones': 0},
        'list_conversations': (_) => {'items': <Object>[]},
        'get_conversation': (_) => {
          'id': 'c-1',
          'categoria': 'mentoria',
          'otro': cardJson(id: 'u-2'),
        },
        'mark_read': (_) => null,
        'get_messages': (p) {
          final all = [for (var i = 1; i <= last; i++) i];
          final after = p['p_after'] as String?;
          final before = p['p_before'] as String?;
          final page = after != null
              ? all.where((i) => id(i).compareTo(after) > 0).take(50).toList()
              : all
                    .where((i) => before == null || id(i).compareTo(before) < 0)
                    .toList()
                    .reversed
                    .take(50)
                    .toList()
                    .reversed
                    .toList();
          return {
            'items': [for (final i in page) messageJson(id(i))],
            'has_more': page.length == 50,
          };
        },
      });
      final c = container(api, FakeRealtime());
      await Future<void>.delayed(Duration.zero);
      final p = chatControllerProvider(conversationId: 'c-1');
      addTearDown(c.listen(p, (_, _) {}).close);
      await c.read(p.future);
      return (c, api, (int n) => last = n);
    }

    final p = chatControllerProvider(conversationId: 'c-1');

    test('pide todas las páginas que faltan: sin huecos', () async {
      final (c, _, setLast) = await open();
      setLast(130);
      await c.read(p.notifier).catchUp();
      expect(c.read(p).value!.messages.map((m) => m.id), [for (var i = 1; i <= 130; i++) id(i)]);
    });

    test('con mucho atraso salta a lo último y lo anterior se carga al subir', () async {
      final (c, api, setLast) = await open();
      setLast(1000);
      await c.read(p.notifier).catchUp();
      expect(count(api, 'get_messages'), 6, reason: 'la primera, 4 de atraso y la última');
      expect(c.read(p).value!.messages.map((m) => m.id), [for (var i = 951; i <= 1000; i++) id(i)]);
      await c.read(p.notifier).loadOlder();
      expect(c.read(p).value!.messages.first.id, id(901));
      expect(c.read(p).value!.messages, hasLength(100));
      expect(c.read(p).value!.messages.last.status, DeliveryStatus.enviado);
    });
  });

  test('comentarios: el propio queda al final aunque falten páginas, sin repetirse', () async {
    Map<String, dynamic> comment(int i) => {
      'id': 'k${i.toString().padLeft(3, '0')}',
      'post_id': 'p',
      'texto': 'Comentario $i',
      'created_at': DateTime.utc(2027).add(Duration(minutes: i)).toIso8601String(),
      'autor': cardJson(id: 'u-9'),
    };
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'add_comment': (_) => comment(99),
      'get_comments': (p) => p['p_cursor'] == null
          ? {
              'items': [comment(0), comment(1)],
              'next_cursor': 'x',
            }
          : {
              'items': [comment(2), comment(3), comment(99)],
              'next_cursor': null,
            },
    });
    final c = container(api, FakeRealtime());
    final list = commentsControllerProvider('p');
    addTearDown(c.listen(list, (_, _) {}).close);
    await c.read(list.future);
    await c.read(list.notifier).add('hola', id: 'k099');
    List<String> ids() => c.read(list).value!.items.map((x) => x.id).toList();
    expect(ids(), ['k000', 'k001', 'k099']);
    await c.read(list.notifier).loadMore();
    expect(ids(), ['k000', 'k001', 'k002', 'k003', 'k099']);
    expect(c.read(list).value!.hasMore, isFalse);
  });

  test('avisos: se cargan más y «sin leer» cuenta también los que no están en pantalla', () async {
    Map<String, dynamic> notif(int i) => {
      'id': 'n$i',
      'tipo': 'nuevo_seguidor',
      'leido': false,
      'created_at': '2027-01-01T10:00:00Z',
      'actores': [cardJson(id: 'u-2')],
    };
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'unread_counts': (_) => {'mensajes': 0, 'notificaciones': 0},
      'mark_notifications_read': (_) => 1,
      'list_notifications': (p) => {
        'items': [notif(p['p_cursor'] == null ? 0 : 1)],
        'no_leidas': 40,
        'next_cursor': p['p_cursor'] == null ? 'x' : null,
      },
    });
    final c = container(api, FakeRealtime());
    addTearDown(c.listen(notificationsControllerProvider, (_, _) {}).close);
    final first = await c.read(notificationsControllerProvider.future);
    c.read(notificationsControllerProvider.notifier).open(first.items.first);
    expect(c.read(notificationsControllerProvider).value!.unread, 39);
    await c.read(notificationsControllerProvider.notifier).loadMore();
    final all = c.read(notificationsControllerProvider).value!;
    expect((all.items.length, all.firstPage, all.hasMore), (2, 1, false));
  });
}
