import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/notifications/application/unread_counts.dart';

/// Heartbeat cada 60 s con la app en primer plano: el push-dispatcher solo envía push de
/// mensajes a quien no está conectado (lo demás llega por Realtime). Al salir de la app se
/// avisa enseguida (si no, los mensajes de los 90 s siguientes no avisaban). Al volver a primer
/// plano reintenta los mensajes pendientes del outbox y pone al día los contadores, porque en
/// segundo plano se pierden los avisos de Realtime.
class Presence with WidgetsBindingObserver {
  Presence(this._beat, this._flushOutbox, {this._leave, this._onResume});

  final Future<void> Function() _beat;
  final Future<void> Function() _flushOutbox;
  final Future<void> Function()? _leave;
  final Future<void> Function()? _onResume;
  bool _away = false;
  Timer? _timer;

  static const interval = Duration(seconds: 60);

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (_away) _resume();
      case AppLifecycleState.paused || AppLifecycleState.hidden || AppLifecycleState.detached:
        _timer?.cancel();
        if (!_away) {
          _away = true;
          final leave = _leave;
          if (leave != null) unawaited(_safe(leave));
        }
      case AppLifecycleState.inactive:
        // Un diálogo del sistema o el centro de notificaciones: sigue en la app.
        break;
    }
  }

  void _resume() {
    _away = false;
    _timer?.cancel();
    unawaited(_safe(_beat));
    unawaited(_safe(_flushOutbox));
    final onResume = _onResume;
    if (onResume != null) unawaited(_safe(onResume));
    _timer = Timer.periodic(interval, (_) => unawaited(_safe(_beat)));
  }

  static Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } on Object {
      // sin conexión: se reintentará
    }
  }
}

final presenceProvider = Provider<Presence?>((ref) {
  if (ref.watch(sessionUserIdProvider) == null) return null;
  final p = Presence(
    () => ref.read(messagingRepositoryProvider).heartbeat(),
    () => ref.read(messageOutboxProvider).flush(),
    leave: () => ref.read(messagingRepositoryProvider).heartbeat(online: false),
    onResume: () => ref.read(unreadProvider.notifier).refresh(),
  )..start();
  ref.onDispose(p.stop);
  return p;
});
