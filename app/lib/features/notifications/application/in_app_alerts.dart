import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';
import 'package:icex_atlas/features/notifications/domain/app_notification.dart';

/// Aviso emergente dentro de la app: cuando alguien interactúa contigo (te sigue, comenta,
/// comparte, te reta, te escribe…) mientras la usas. Fuera de la app llega el push.
sealed class InAppAlert {
  const InAppAlert();

  String get route;

  /// Para no repetir el mismo aviso.
  String get key;
}

final class NotificationAlert extends InAppAlert {
  const NotificationAlert(this.notification);

  final AppNotification notification;

  @override
  String get route => notification.route;

  @override
  String get key => 'n:${notification.id}:${notification.total}';
}

final class MessageAlert extends InAppAlert {
  const MessageAlert({
    required this.conversationId,
    required this.senderName,
    required this.preview,
    required this.messageId,
  });

  final String conversationId;
  final String senderName;
  final String preview;
  final String messageId;

  @override
  String get route => '/mensajes/$conversationId';

  @override
  String get key => 'm:$messageId';
}

/// Ruta que se está viendo (la pone el router): no se avisa de un mensaje de la
/// conversación abierta ni de notificaciones con el centro de notificaciones delante.
final currentLocationProvider = NotifierProvider<CurrentLocation, String>(CurrentLocation.new);

class CurrentLocation extends Notifier<String> {
  @override
  String build() => '/';

  // ignore: use_setters_to_change_properties (API de Notifier)
  void set(String location) => state = location;
}

/// Si el socio ha desactivado los avisos emergentes (se guarda en el dispositivo).
class InAppAlertsEnabled extends AsyncNotifier<bool> {
  static const _key = 'ui:in-app-alerts-off';

  @override
  Future<bool> build() async {
    final db = ref.watch(appDatabaseProvider);
    final row = await (db.select(
      db.cachedPages,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    return row == null;
  }

  Future<void> set({required bool enabled}) async {
    state = AsyncData(enabled);
    final db = ref.read(appDatabaseProvider);
    if (enabled) {
      await (db.delete(db.cachedPages)..where((t) => t.key.equals(_key))).go();
    } else {
      await db
          .into(db.cachedPages)
          .insertOnConflictUpdate(
            CachedPagesCompanion(
              key: const Value(_key),
              json: const Value('true'),
              updatedAt: Value(DateTime.now()),
            ),
          );
    }
  }
}

final inAppAlertsEnabledProvider = AsyncNotifierProvider<InAppAlertsEnabled, bool>(
  InAppAlertsEnabled.new,
);

/// El aviso que se está mostrando (null = ninguno). Si llegan varios seguidos se muestra
/// el último: un aviso tapa al anterior en lugar de encolar una ristra.
class InAppAlerts extends Notifier<InAppAlert?> {
  final _seen = <String>{};

  @override
  InAppAlert? build() {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return null;
    final sub = ref.watch(realtimeGatewayProvider).userEvents(userId).listen(_onEvent);
    ref.onDispose(() => unawaited(sub.cancel()));
    return null;
  }

  bool get _enabled => ref.read(inAppAlertsEnabledProvider).value ?? true;

  Future<void> _onEvent(UserEvent e) async {
    if (!_enabled) return;
    final here = ref.read(currentLocationProvider);
    switch (e.kind) {
      case 'message':
        final conv = e.payload['conversation_id'] as String?;
        final msg = e.payload['message_id'] as String?;
        if (conv == null || msg == null || here == '/mensajes/$conv') return;
        _show(
          MessageAlert(
            conversationId: conv,
            messageId: msg,
            senderName: e.payload['nombre'] as String? ?? '',
            preview: e.payload['preview'] as String? ?? '',
          ),
        );
      case 'notification':
        final id = e.payload['notification_id'] as String?;
        if (id == null || here == '/notificaciones') return;
        try {
          final n = await ref.read(notificationsRepositoryProvider).get(id);
          // Los mensajes ya avisan con su propio evento (con nombre y vista previa).
          if (n != null && n.tipo != NotificationTipo.mensaje && ref.mounted) {
            _show(NotificationAlert(n));
          }
        } on Object {
          // sin red: el aviso queda en el centro de notificaciones
        }
    }
  }

  void _show(InAppAlert a) {
    if (!_seen.add(a.key)) return;
    state = a;
    ref.read(uiSoundsProvider).play(UiSound.notify);
  }

  void dismiss() => state = null;
}

final inAppAlertsProvider = NotifierProvider<InAppAlerts, InAppAlert?>(InAppAlerts.new);
