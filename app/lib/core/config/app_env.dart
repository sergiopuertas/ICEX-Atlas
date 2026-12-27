// Los valores de `fromEnvironment` cambian en compilación; el analizador los evalúa sin
// defines y los marca como redundantes, por eso se desactiva la regla en este fichero.
// ignore_for_file: avoid_redundant_argument_values

/// Configuración inyectada en compilación con `--dart-define` (o `--dart-define-from-file`).
///
/// Ver `app/env/example.json` y `docs/beta.md`. Nunca se incluye aquí la clave
/// `service_role`: la app solo conoce la clave pública (anon/publishable).
class AppEnv {
  const AppEnv({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.oidcProvider,
    required this.authRedirect,
    required this.environment,
    this.sentryDsn = '',
    this.mapTileUrl = defaultTileUrl,
    this.mapTileAttribution = defaultTileAttribution,
    this.associationWebUrl = defaultAssociationWebUrl,
    this.membershipUrl = defaultMembershipUrl,
    this.showDemoBanner = false,
    this.devLoginRequested = false,
    this.authMode = 'oidc',
    this.feedbackUrl = '',
    this.privacyUrl = '',
    this.shareBaseUrl = defaultShareBaseUrl,
    this.externalShare = false,
    this.orientadorIa = false,
  });

  factory AppEnv.fromEnvironment() => const AppEnv(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:54321'),
    supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
    oidcProvider: String.fromEnvironment('OIDC_PROVIDER', defaultValue: 'custom:icex-alumni'),
    authRedirect: String.fromEnvironment(
      'AUTH_REDIRECT',
      defaultValue: 'es.icexalumni.atlas://login-callback',
    ),
    environment: String.fromEnvironment('APP_ENV', defaultValue: 'local'),
    sentryDsn: String.fromEnvironment('SENTRY_DSN'),
    mapTileUrl: String.fromEnvironment('MAP_TILE_URL', defaultValue: defaultTileUrl),
    mapTileAttribution: String.fromEnvironment(
      'MAP_TILE_ATTRIBUTION',
      defaultValue: defaultTileAttribution,
    ),
    associationWebUrl: String.fromEnvironment(
      'ASSOCIATION_WEB_URL',
      defaultValue: defaultAssociationWebUrl,
    ),
    membershipUrl: String.fromEnvironment('MEMBERSHIP_URL', defaultValue: defaultMembershipUrl),
    showDemoBanner: bool.fromEnvironment('SHOW_DEMO_BANNER', defaultValue: true),
    devLoginRequested: bool.fromEnvironment('DEV_LOGIN'),
    authMode: String.fromEnvironment('AUTH_MODE', defaultValue: 'oidc'),
    feedbackUrl: String.fromEnvironment('FEEDBACK_URL'),
    privacyUrl: String.fromEnvironment('PRIVACY_URL'),
    shareBaseUrl: String.fromEnvironment('SHARE_BASE_URL', defaultValue: defaultShareBaseUrl),
    externalShare: bool.fromEnvironment('EXTERNAL_SHARE'),
    orientadorIa: bool.fromEnvironment('ORIENTADOR_IA'),
  );

  /// Web de la asociación (antes `icex-alumni.es`, un dominio que no existe: el botón
  /// «Ir a la web de ICEX Alumni» no abría nada).
  static const defaultAssociationWebUrl = 'https://icex-alumni.com';

  /// Página para hacerse socio, a la que se envía a quien entra sin membresía.
  static const defaultMembershipUrl = 'https://icex-alumni.com/hazte-alumni/';

  /// Dominio de los enlaces para compartir (vista previa y abrir la app). Ver la Edge Function
  /// `share` y docs/runbook.md. Tiene que coincidir con Associated Domains (iOS) y el
  /// intent-filter con autoVerify (Android).
  static const defaultShareBaseUrl = 'https://atlas.icex-alumni.com';

  static const defaultTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const defaultTileAttribution = '© OpenStreetMap contributors';

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String oidcProvider;
  final String authRedirect;
  final String environment;
  final String sentryDsn;
  final String mapTileUrl;
  final String mapTileAttribution;
  final String associationWebUrl;
  final String membershipUrl;
  final bool showDemoBanner;

  /// Valor de DEV_LOGIN tal cual llega; usa [devLogin], que lo ignora en producción.
  final bool devLoginRequested;

  /// `oidc`: «Entrar con mi cuenta ICEX Alumni» (socios). `password`: beta abierta con
  /// registro por email y contraseña (ver docs/beta.md). `guest`: beta de invitados, sin
  /// ningún tipo de autenticación (ver docs/beta-invitados.md).
  final String authMode;

  /// Formulario o correo para que los probadores de la beta envíen comentarios.
  final String feedbackUrl;

  /// Política de privacidad (obligatoria para registrarse en la beta y para las tiendas).
  final String privacyUrl;

  /// Base de los enlaces públicos: `https://<dominio>/p/<id>`… Vacío = compartir solo texto.
  final String shareBaseUrl;

  /// Compartir fuera de la app (enlaces con vista previa, «Copiar enlace», botón de compartir
  /// en perfiles y clubs). Apagado por defecto desde la beta 1.2.1 mientras el dominio de los
  /// enlaces no funciona: el código sigue entero y se vuelve a encender con
  /// `--dart-define=EXTERNAL_SHARE=true`, sin tocar nada más. Ver D-045.
  final bool externalShare;

  /// Orientador con IA (guiado y chat). Apagado por defecto: el Orientador busca publicaciones
  /// del feed y ayuda a afinar, sin IA ni coste. Encenderlo (`ORIENTADOR_IA=true`) solo tiene
  /// sentido con un proveedor de IA configurado en el servidor (docs/beta.md). Ver D-049.
  final bool orientadorIa;

  bool get passwordAuth => authMode == 'password';

  /// Beta de invitados: se entra solo con un nombre (sesión anónima de Supabase).
  /// NUNCA en un build de producción, aunque se pase `AUTH_MODE=guest`; en ese caso la app
  /// vuelve al acceso de socios. El backend, además, solo la acepta con `guest_beta`.
  bool get guestAuth => authMode == 'guest' && !isProduction;

  bool get isProduction => environment == 'production';

  /// Acceso rápido de desarrollo (cuentas de prueba con contraseña, sin navegador).
  /// Solo con `DEV_LOGIN=true` y NUNCA en un build de producción, aunque se pase el define.
  bool get devLogin => devLoginRequested && !isProduction;
  bool get hasSentry => sentryDsn.isNotEmpty;
}
