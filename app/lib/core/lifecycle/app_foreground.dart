import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cuenta las veces que la app vuelve a primer plano después de haber salido de ella.
///
/// En segundo plano el sistema corta Realtime y los temporizadores, así que lo que cambió
/// mientras tanto (mensajes, juegos del día) no llega solo. Quien muestre datos «en vivo»
/// escucha este contador y se pone al día al volver:
///
/// ```dart
/// ref.listen(appForegroundProvider, (_, _) => ref.invalidateSelf());
/// ```
///
/// Solo cuenta las vueltas tras ocultarse la app (`hidden`): un diálogo del sistema o el
/// centro de notificaciones (`inactive`) no la saca de primer plano.
class AppForeground extends Notifier<int> {
  bool _away = false;

  @override
  int build() {
    final listener = AppLifecycleListener(onHide: () => _away = true, onShow: _shown);
    ref.onDispose(listener.dispose);
    return 0;
  }

  void _shown() {
    if (!_away) return;
    _away = false;
    state++;
  }

  /// Para pruebas: simula una vuelta a primer plano.
  @visibleForTesting
  void debugResume() => state++;
}

final appForegroundProvider = NotifierProvider<AppForeground, int>(AppForeground.new);
