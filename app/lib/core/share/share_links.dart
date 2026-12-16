import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/config/app_env.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';

/// Enlaces públicos para compartir fuera de la app, con vista previa (Edge Function `share`):
///   publicación, evento u oferta → `/p/<id>` · club → `/c/<id>` · perfil → `/u/<slug>`
/// Con la app instalada el enlace la abre en la pantalla que toca ([internalRoute]).
class ShareLinks {
  const ShareLinks(this.baseUrl, {this.externalShare = true});

  final String baseUrl;

  /// Interruptor general ([AppEnv.externalShare]); con él apagado no se ofrece compartir fuera.
  final bool externalShare;

  /// Hay enlaces públicos que ofrecer. Los enlaces entrantes ([internalRoute]) se siguen
  /// abriendo aunque esté apagado, por si alguien tiene uno de antes.
  bool get enabled => externalShare && baseUrl.isNotEmpty;

  String _base() => baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  Uri post(String id) => Uri.parse('${_base()}/p/${Uri.encodeComponent(id)}');
  Uri club(String id) => Uri.parse('${_base()}/c/${Uri.encodeComponent(id)}');
  Uri profile(String slug) => Uri.parse('${_base()}/u/${Uri.encodeComponent(slug)}');

  /// Ruta interna de un enlace entrante: el web (`https://<dominio>/p/<id>`) o el esquema
  /// propio que usa la página cuando el sistema no abre la app solo
  /// (`es.icexalumni.atlas://atlas/p/<id>`). `null` si no es un enlace de compartir.
  String? internalRoute(Uri uri) {
    final base = Uri.tryParse(baseUrl);
    final isWeb =
        (uri.scheme == 'https' || uri.scheme == 'http') && base != null && uri.host == base.host;
    final isScheme = uri.scheme == appScheme && uri.host == 'atlas';
    if (!isWeb && !isScheme) return null;
    return sharePathToRoute(uri.path);
  }

  static const appScheme = 'es.icexalumni.atlas';
}

final _id = RegExp(r'^[A-Za-z0-9-]{3,80}$');

/// `/p/<id>` → detalle, `/c/<id>` → club, `/u/<slug>` → perfil. `null` si no encaja.
String? sharePathToRoute(String path) {
  final parts = path.split('/').where((s) => s.isNotEmpty).toList();
  if (parts.length != 2 || !_id.hasMatch(parts[1])) return null;
  return switch (parts[0]) {
    'p' => Routes.post(parts[1]),
    'c' => Routes.club(parts[1]),
    'u' => Routes.profile(parts[1]),
    _ => null,
  };
}

final shareLinksProvider = Provider<ShareLinks>((ref) {
  final env = ref.watch(appEnvProvider);
  return ShareLinks(env.shareBaseUrl, externalShare: env.externalShare);
});
