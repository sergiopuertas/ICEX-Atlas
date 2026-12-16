import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/push/push_service.dart';
import 'package:icex_atlas/features/notifications/data/notifications_repository.dart';
import 'package:icex_atlas/features/notifications/domain/app_notification.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Resultado de «Probar notificaciones», de lo que más ayuda a lo que menos.
sealed class PushTestOutcome {
  const PushTestOutcome();
}

/// El móvil no puede recibir avisos (Firebase, permiso o alta del dispositivo).
class PushTestDevice extends PushTestOutcome {
  const PushTestDevice(this.readiness);
  final PushReadiness readiness;
}

/// El servidor ha repartido el aviso: [delivery] dice si el proveedor lo aceptó y
/// [received], si además ha llegado a este móvil (con la app delante lo recibe la app).
class PushTestDelivered extends PushTestOutcome {
  const PushTestDelivered(this.delivery, this.status, {this.received = false});
  final PushDelivery delivery;
  final PushStatus status;
  final bool received;
}

/// El servidor no lo ha repartido a tiempo.
class PushTestTimeout extends PushTestOutcome {
  const PushTestTimeout(this.status);
  final PushStatus status;
}

/// Comprueba el móvil, pide al servidor un aviso de prueba y espera a ver qué pasó con él
/// (`api.push_status` guarda el resultado de cada envío, con el error exacto de FCM).
Future<PushTestOutcome> runPushTest({
  required PushService? push,
  required NotificationsRepository repo,
  Duration timeout = const Duration(seconds: 15),
  Duration poll = const Duration(milliseconds: 1500),
  Duration receiveWait = const Duration(seconds: 8),
}) async {
  final readiness = push == null ? PushReadiness.notConfigured : await push.ensureReady();
  if (readiness != PushReadiness.ready) return PushTestDevice(readiness);

  final arrived = Completer<void>();
  final sub = push!.foregroundMessages.listen((m) {
    if (m.data['tipo'] == 'prueba' && !arrived.isCompleted) arrived.complete();
  });
  try {
    final before = DateTime.now().toUtc().subtract(const Duration(seconds: 2));
    await repo.sendTestPush();
    final deadline = DateTime.now().add(timeout);
    var status = await repo.pushStatus();
    while (true) {
      final d = status.envios
          .where((e) => e.tipo == 'prueba' && e.createdAt.toUtc().isAfter(before))
          .firstOrNull;
      if (d != null) {
        if (d.ok && d.proveedor != 'mock' && !arrived.isCompleted) {
          await arrived.future.timeout(receiveWait, onTimeout: () {});
        }
        return PushTestDelivered(d, status, received: arrived.isCompleted);
      }
      if (DateTime.now().isAfter(deadline)) return PushTestTimeout(status);
      await Future<void>.delayed(poll);
      status = await repo.pushStatus();
    }
  } finally {
    await sub.cancel();
  }
}

/// Texto para la persona según el resultado.
String pushTestMessage(AppLocalizations l, PushTestOutcome o) => switch (o) {
  PushTestDevice(readiness: PushReadiness.notConfigured) => l.pushTestNotConfigured,
  PushTestDevice(readiness: PushReadiness.permissionDenied) => l.pushTestPermissionDenied,
  PushTestDevice() => l.pushTestNoToken,
  PushTestDelivered(:final delivery) when delivery.ok && delivery.proveedor == 'mock' =>
    l.pushTestMock,
  PushTestDelivered(:final delivery, received: true) when delivery.ok => l.pushTestReceived,
  PushTestDelivered(:final delivery) when delivery.ok => l.pushTestOk,
  PushTestDelivered(:final delivery) when delivery.error == 'sin_dispositivo' => l.pushTestNoDevice,
  PushTestDelivered(:final delivery) => l.pushTestRejected(delivery.error ?? '?'),
  PushTestTimeout(:final status) when status.dispatcherUnauthorized => l.pushTestUnauthorized,
  PushTestTimeout(:final status) => l.pushTestTimeout(status.pendientes),
};

/// Fila de Ajustes › Notificaciones que lanza la prueba y enseña el resultado.
class PushTestTile extends ConsumerStatefulWidget {
  const PushTestTile({super.key});

  @override
  ConsumerState<PushTestTile> createState() => _PushTestTileState();
}

class _PushTestTileState extends ConsumerState<PushTestTile> {
  bool _running = false;

  Future<void> _run() async {
    final l = AppLocalizations.of(context);
    setState(() => _running = true);
    String text;
    var ok = false;
    try {
      final o = await runPushTest(
        push: ref.read(pushServiceProvider),
        repo: ref.read(notificationsRepositoryProvider),
      );
      text = pushTestMessage(l, o);
      ok = o is PushTestDelivered && o.delivery.ok && o.delivery.proveedor != 'mock';
    } on Object catch (e) {
      text = ErrorView.messageFor(l, e);
    }
    if (!mounted) return;
    setState(() => _running = false);
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('push-test-result'),
          icon: Icon(ok ? Icons.notifications_active_rounded : Icons.notifications_off_rounded),
          title: Text(l.pushTestTitle),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListTile(
      key: const Key('push-test'),
      leading: _running
          ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.notifications_active_outlined),
      title: Text(l.pushTestTitle),
      subtitle: Text(_running ? l.pushTestSending : l.pushTestSubtitle),
      enabled: !_running,
      onTap: _running ? null : _run,
    );
  }
}
