import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/share/share_links.dart';

/// Enlaces que abren la app: `https://<dominio de enlaces>/p/<id>` (Universal Links en iOS,
/// App Links en Android) y el esquema propio `es.icexalumni.atlas://atlas/p/<id>` que usa la
/// página web cuando el sistema no abre la app solo.
///
/// El enlace de vuelta del login (`…://login-callback`) lo atiende Supabase; aquí se ignora.
/// Si llega sin sesión iniciada (o mientras carga), se guarda y se abre al entrar.
class DeepLinks {
  DeepLinks({
    required this.links,
    required this.open,
    required this.signedIn,
    required Stream<Uri> incoming,
    Future<Uri?>? initial,
  }) {
    _sub = incoming.listen(handle);
    if (initial != null) unawaited(initial.then((u) => u == null ? null : handle(u)));
  }

  final ShareLinks links;
  final void Function(String route) open;
  final bool Function() signedIn;
  late final StreamSubscription<Uri> _sub;
  String? _pending;
  String? _last;
  DateTime? _lastAt;

  /// Ruta guardada hasta que haya sesión.
  String? get pending => _pending;

  void handle(Uri uri) {
    final route = links.internalRoute(uri);
    if (route == null) return;
    // El enlace inicial puede llegar dos veces (getInitialLink y el stream).
    final now = DateTime.now();
    if (route == _last &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(seconds: 2)) {
      return;
    }
    _last = route;
    _lastAt = now;
    if (signedIn()) {
      open(route);
    } else {
      _pending = route;
    }
  }

  /// Al iniciar sesión: abre el enlace que esperaba.
  void onSignedIn() {
    final p = _pending;
    _pending = null;
    if (p != null) open(p);
  }

  Future<void> dispose() => _sub.cancel();
}

final deepLinksProvider = Provider<DeepLinks?>((ref) {
  if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
  final AppLinks appLinks;
  try {
    appLinks = AppLinks();
  } on Object {
    return null; // plataforma sin plugin (tests)
  }
  bool isSignedIn() => ref.read(sessionControllerProvider) is SignedIn;
  void open(String route) {
    // Tras el primer frame: el router ya ha resuelto la pantalla de inicio.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(ref.read(appRouterProvider).push<void>(route)),
    );
  }

  final d = DeepLinks(
    links: ref.read(shareLinksProvider),
    open: open,
    signedIn: isSignedIn,
    incoming: appLinks.uriLinkStream,
    initial: appLinks.getInitialLink(),
  );
  ref
    ..listen(sessionControllerProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) d.onSignedIn();
    })
    ..onDispose(() => unawaited(d.dispose()));
  return d;
});
