import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/push/push_service.dart';
import 'package:icex_atlas/features/notifications/data/notifications_repository.dart';
import 'package:icex_atlas/features/settings/presentation/push_test.dart';
import 'package:icex_atlas/l10n/app_localizations_es.dart';

import '../helpers/fakes.dart';

/// Móvil simulado: dice si está listo y deja «recibir» avisos con la app delante.
class _FakePush extends PushService {
  _FakePush(super._ref, this.readiness);

  final PushReadiness readiness;
  final received = StreamController<RemoteMessage>.broadcast();

  @override
  Stream<RemoteMessage> get foregroundMessages => received.stream;

  @override
  Future<PushReadiness> ensureReady() async => readiness;
}

void main() {
  final l = AppLocalizationsEs();
  late ProviderContainer container;
  late PushService Function(PushReadiness) push;

  setUp(() {
    container = ProviderContainer();
    final holder = Provider<Ref>((ref) => ref);
    push = (r) => _FakePush(container.read(holder), r);
  });
  tearDown(() => container.dispose());

  Map<String, dynamic> status(List<Map<String, dynamic>> envios, {Map<String, int>? llamadas}) => {
    'dispositivos': [
      {'plataforma': 'android'},
    ],
    'envios': envios,
    'pendientes': {'push': 3, 'mensajes': 0},
    'llamadas_ultima_hora': llamadas ?? {'200': 10},
  };
  Map<String, dynamic> envio({bool ok = true, String? error, String proveedor = 'fcm'}) => {
    'tipo': 'prueba',
    'ok': ok,
    'error': error,
    'proveedor': proveedor,
    'created_at': DateTime.now().toUtc().toIso8601String(),
  };

  Future<PushTestOutcome> run(
    PushReadiness readiness,
    FakeApiClient api, {
    void Function(_FakePush p)? onSent,
  }) {
    final p = push(readiness) as _FakePush;
    api.responders['send_test_push'] = (_) {
      onSent?.call(p);
      return {'dispositivos': 1};
    };
    return runPushTest(
      push: p,
      repo: NotificationsRepository(api),
      timeout: const Duration(milliseconds: 300),
      poll: const Duration(milliseconds: 10),
      receiveWait: const Duration(milliseconds: 100),
    );
  }

  test('sin permiso del sistema no llama al servidor y lo explica', () async {
    final api = FakeApiClient({});
    final o = await run(PushReadiness.permissionDenied, api);
    expect(pushTestMessage(l, o), l.pushTestPermissionDenied);
    expect(api.calls.where((c) => c.name == 'send_test_push'), isEmpty);
    expect(
      pushTestMessage(l, const PushTestDevice(PushReadiness.notConfigured)),
      l.pushTestNotConfigured,
    );
    expect(pushTestMessage(l, const PushTestDevice(PushReadiness.noToken)), l.pushTestNoToken);
  });

  test('llega al móvil → «¡Funciona!»', () async {
    final api = FakeApiClient({
      'push_status': (_) => status([envio()]),
    });
    final o = await run(
      PushReadiness.ready,
      api,
      onSent: (p) => Timer(
        const Duration(milliseconds: 20),
        () => p.received.add(const RemoteMessage(data: {'tipo': 'prueba'})),
      ),
    );
    expect(o, isA<PushTestDelivered>().having((d) => d.received, 'received', isTrue));
    expect(pushTestMessage(l, o), l.pushTestReceived);
  });

  test('FCM lo acepta pero no llega con la app delante → entregado, con consejos', () async {
    final api = FakeApiClient({
      'push_status': (_) => status([envio()]),
    });
    final o = await run(PushReadiness.ready, api);
    expect(pushTestMessage(l, o), l.pushTestOk);
  });

  test('FCM lo rechaza → enseña el error exacto', () async {
    final api = FakeApiClient({
      'push_status': (_) =>
          status([envio(ok: false, error: '403 PERMISSION_DENIED SENDER_ID_MISMATCH')]),
    });
    final o = await run(PushReadiness.ready, api);
    expect(pushTestMessage(l, o), l.pushTestRejected('403 PERMISSION_DENIED SENDER_ID_MISMATCH'));
  });

  test('servidor sin Firebase (simulador) y móvil no registrado', () async {
    var api = FakeApiClient({
      'push_status': (_) => status([envio(proveedor: 'mock')]),
    });
    expect(pushTestMessage(l, await run(PushReadiness.ready, api)), l.pushTestMock);
    api = FakeApiClient({
      'push_status': (_) => status([envio(ok: false, error: 'sin_dispositivo')]),
    });
    expect(pushTestMessage(l, await run(PushReadiness.ready, api)), l.pushTestNoDevice);
  });

  test('el repartidor no reparte: atasco o claves de servicio distintas (401)', () async {
    var api = FakeApiClient({'push_status': (_) => status([])});
    expect(pushTestMessage(l, await run(PushReadiness.ready, api)), l.pushTestTimeout(3));
    api = FakeApiClient({
      'push_status': (_) => status([], llamadas: {'401': 12}),
    });
    expect(pushTestMessage(l, await run(PushReadiness.ready, api)), l.pushTestUnauthorized);
  });

  test('un envío de prueba anterior no cuenta como el de ahora', () async {
    final old = envio()..['created_at'] = '2026-01-01T00:00:00Z';
    final api = FakeApiClient({
      'push_status': (_) => status([old]),
    });
    expect(await run(PushReadiness.ready, api), isA<PushTestTimeout>());
  });
}
