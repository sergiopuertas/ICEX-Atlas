// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'ICEX Atlas';

  @override
  String get loginTitle => 'Tu red profesional ICEX';

  @override
  String get loginSubtitle => 'La comunidad privada de becarios y alumni de todas las promociones.';

  @override
  String get loginButton => 'Entrar con mi cuenta ICEX Alumni';

  @override
  String get loginPrivacyNote =>
      'Solo para socios verificados de ICEX Alumni. Usamos tu cuenta de la web de la asociación.';

  @override
  String get loginInProgress => 'Conectando con ICEX Alumni…';

  @override
  String get loginError => 'No se pudo iniciar sesión. Inténtalo de nuevo.';

  @override
  String get accessDeniedTitle => 'Acceso solo para socios';

  @override
  String get accessDeniedBody =>
      'La cuenta con la que has entrado no figura como socia de ICEX Alumni. Hazte socio en la web de la asociación o entra con otra cuenta.';

  @override
  String get accessDeniedWeb => 'Hacerme socio de ICEX Alumni';

  @override
  String get accessDeniedRetry => 'Volver al inicio';

  @override
  String get navHome => 'Inicio';

  @override
  String get navNetwork => 'Red';

  @override
  String get navMap => 'Mapa';

  @override
  String get navMessages => 'Mensajes';

  @override
  String get navOrientador => 'Orientador';

  @override
  String get navNews => 'Novedades';

  @override
  String get navProfile => 'Perfil';

  @override
  String get navNotifications => 'Notificaciones';

  @override
  String get navSettings => 'Ajustes';

  @override
  String unreadBadge(int count) {
    return '$count sin leer';
  }

  @override
  String get demoBanner =>
      'Comunidad de demostración · Perfiles, publicaciones, oportunidades y conversaciones ficticios.';

  @override
  String get homeTitle => 'Inicio · ICEX Atlas';

  @override
  String get followers => 'Seguidores';

  @override
  String get following => 'Siguiendo';

  @override
  String get followersEmpty => 'Aún no tiene seguidores.';

  @override
  String get followingEmpty => 'Aún no sigue a nadie.';

  @override
  String get composerHint => 'Comparte una novedad con la red ICEX Alumni…';

  @override
  String get composerPhoto => 'Foto';

  @override
  String get composerOffer => 'Oferta';

  @override
  String get composerPublish => 'Publicar';

  @override
  String get composerPublishing => 'Publicando…';

  @override
  String get composerType => 'Tipo de publicación';

  @override
  String get postTypeGeneral => 'General';

  @override
  String get postTypeEvent => 'Evento';

  @override
  String get postTypeJob => 'Oportunidad laboral';

  @override
  String get postTypeAchievement => 'Logro';

  @override
  String get postTypeOfficial => 'Comunicado de la asociación';

  @override
  String get recommend => 'Recomendar';

  @override
  String get comment => 'Comentar';

  @override
  String get share => 'Compartir';

  @override
  String get send => 'Enviar';

  @override
  String recommendationsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recomendaciones',
      one: '1 recomendación',
    );
    return '$_temp0';
  }

  @override
  String commentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comentarios',
      one: '1 comentario',
    );
    return '$_temp0';
  }

  @override
  String sharedFrom(String name) {
    return 'Compartido de $name';
  }

  @override
  String get commentHint => 'Escribe un comentario…';

  @override
  String get commentsTitle => 'Comentarios';

  @override
  String get noComments => 'Sé la primera persona en comentar.';

  @override
  String get shareInNetwork => 'Compartir en la red';

  @override
  String get shareExternal => 'Compartir fuera de la app';

  @override
  String get report => 'Denunciar';

  @override
  String get deletePost => 'Eliminar publicación';

  @override
  String get loadMore => 'Ver más';

  @override
  String get pinned => 'Fijado';

  @override
  String get communityStatsTitle => 'La comunidad en cifras';

  @override
  String get statsAlumni => 'Alumni';

  @override
  String get statsActive => 'Activos';

  @override
  String get statsCountries => 'Países';

  @override
  String get statsPromotions => 'Promociones';

  @override
  String get suggestionsTitle => 'Personas que quizá conozcas';

  @override
  String get newsTitle => 'Novedades de la asociación';

  @override
  String newsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comunicados de la asociación',
      one: '1 comunicado de la asociación',
    );
    return '$_temp0';
  }

  @override
  String get networkTitle => 'Red de alumni';

  @override
  String networkSubtitle(int members, int countries, int promos) {
    return '$members miembros · $countries países · $promos promociones';
  }

  @override
  String get tabAll => 'Todos';

  @override
  String tabMyPromo(int promo) {
    return 'Mi promoción ($promoª)';
  }

  @override
  String get tabAbroad => 'En el exterior';

  @override
  String get tabActive => 'ACTIVO';

  @override
  String get searchDirectoryHint => 'Nombre, promoción, empresa, ciudad…';

  @override
  String get searchDirectoryLabel => 'Buscar en el directorio';

  @override
  String get allPromotions => 'Todas las promociones';

  @override
  String promotionLabel(int promo) {
    return '$promoª promoción';
  }

  @override
  String get allPhases => 'Todas las fases';

  @override
  String resultsCount(int shown, int total) {
    return '$shown de $total resultados';
  }

  @override
  String get noResults => 'No hay alumni que coincidan con tu búsqueda.';

  @override
  String get follow => 'Seguir';

  @override
  String get followingButton => 'Siguiendo';

  @override
  String get phase0 => 'Fase 0';

  @override
  String get phase1 => 'Fase I';

  @override
  String get phase2 => 'Fase II';

  @override
  String get phaseActive => 'ACTIVO';

  @override
  String get mapTitle => 'Mapa de la comunidad';

  @override
  String mapSubtitle(int alumni, int clubs) {
    return '$alumni alumni · $clubs clubs en esta vista';
  }

  @override
  String get mapYou => 'Tú';

  @override
  String get feedTabGeneral => 'General';

  @override
  String get feedTabFollowing => 'Siguiendo';

  @override
  String get mapScopeAll => 'Toda la comunidad';

  @override
  String get mapScopeNetwork => 'Mi red';

  @override
  String get mapNetworkEmpty => 'Nadie de tu red en esta zona. Aleja el mapa o sigue a más gente.';

  @override
  String get mapAddCity => 'Pon tu ciudad y tu país en el perfil para salir en el mapa.';

  @override
  String get mapAddCityAction => 'Añadir';

  @override
  String get mapAttributionShow => 'Ver atribución del mapa';

  @override
  String get mapAttributionHide => 'Ocultar atribución del mapa';

  @override
  String get mapFilters => 'Filtros';

  @override
  String get mapShowClubs => 'Mostrar clubs locales';

  @override
  String get mapPhases => 'Fases';

  @override
  String mapClusterTitle(int count) {
    return '$count alumni en esta zona';
  }

  @override
  String get mapZoomIn => 'Acercar para ver más';

  @override
  String clubMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get clubJoin => 'Unirme al club';

  @override
  String get clubLeave => 'Salir del club';

  @override
  String get clubUpcoming => 'Próximos eventos';

  @override
  String get clubNoEvents => 'No hay eventos programados.';

  @override
  String get clubsTitle => 'Clubes';

  @override
  String get clubsSubtitle =>
      'Grupos locales de alumni: quedadas, afterworks y eventos en tu ciudad.';

  @override
  String get clubsSearch => 'Buscar por nombre, ciudad o país';

  @override
  String get clubsMine => 'Mis clubes';

  @override
  String get clubsAll => 'Todos los clubes';

  @override
  String get clubsEmpty => 'Aún no hay clubes. ¡Crea el primero!';

  @override
  String get clubsNoResults => 'Ningún club coincide con la búsqueda.';

  @override
  String get clubCreate => 'Crear club';

  @override
  String get clubCreateHelp =>
      'Serás admin del club: aceptarás a quien pida entrar y podrás nombrar a otros admins.';

  @override
  String get clubName => 'Nombre del club';

  @override
  String get clubCity => 'Ciudad';

  @override
  String get clubCountry => 'País';

  @override
  String get clubDescription => 'Descripción (qué hacéis, cada cuánto quedáis…)';

  @override
  String get clubLocation => 'Ubicación en el mapa';

  @override
  String get clubLocationHelp => 'Toca el mapa para situar el club.';

  @override
  String get clubLocationMissing => 'Toca el mapa para situar el club';

  @override
  String get clubApproval => 'Pedir aprobación para entrar';

  @override
  String get clubApprovalHelp =>
      'Un admin acepta cada solicitud. Si lo desactivas, cualquiera entra directamente.';

  @override
  String get clubRequestJoin => 'Solicitar unirme';

  @override
  String get clubRequestSent => 'Solicitud enviada';

  @override
  String get clubRequestCancel => 'Retirar solicitud';

  @override
  String get clubRequestMessage => 'Mensaje para los admins (opcional)';

  @override
  String clubRequestDialogTitle(String club) {
    return 'Pedir entrar en $club';
  }

  @override
  String get clubRequestDialogBody => 'Un admin del club revisará tu solicitud y te avisaremos.';

  @override
  String get clubSendRequest => 'Enviar solicitud';

  @override
  String get clubYouAreAdmin => 'Eres admin';

  @override
  String get clubAdmins => 'Admins';

  @override
  String get clubRequests => 'Solicitudes';

  @override
  String clubRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count solicitudes',
      one: '1 solicitud',
      zero: 'Solicitudes',
    );
    return '$_temp0';
  }

  @override
  String get clubRequestsEmpty => 'No hay solicitudes pendientes.';

  @override
  String get clubAccept => 'Aceptar';

  @override
  String get clubReject => 'Rechazar';

  @override
  String get clubMembersTitle => 'Miembros';

  @override
  String get clubMakeAdmin => 'Hacer admin';

  @override
  String get clubRemoveAdmin => 'Quitar admin';

  @override
  String get clubEdit => 'Editar club';

  @override
  String get clubOpenBadge => 'Abierto';

  @override
  String get clubApprovalBadge => 'Con aprobación';

  @override
  String get eventRegister => 'Inscribirme';

  @override
  String get eventRegistered => 'Inscrito';

  @override
  String get eventWaitlist => 'En lista de espera';

  @override
  String get eventCancel => 'Cancelar inscripción';

  @override
  String eventSeats(int taken, int total) {
    return '$taken / $total plazas';
  }

  @override
  String get eventOnline => 'Online';

  @override
  String get messagesTitle => 'Mensajes';

  @override
  String messagesSubtitle(int conversations, int unread) {
    return '$conversations conversaciones · $unread mensajes sin leer';
  }

  @override
  String get conversationsTitle => 'Conversaciones';

  @override
  String get noConversations =>
      'Aún no tienes conversaciones. Escribe a un alumni desde su perfil o desde una publicación.';

  @override
  String get messageHint => 'Escribe un mensaje…';

  @override
  String get messageSend => 'Enviar mensaje';

  @override
  String get messageCategory => 'Categoría';

  @override
  String newConversation(String name) {
    return 'Nueva conversación con $name';
  }

  @override
  String get messageSending => 'Enviando…';

  @override
  String get messageSent => 'Enviado';

  @override
  String get messageRead => 'Leído';

  @override
  String get messageFailed => 'No enviado. Toca para reintentar.';

  @override
  String get back => 'Volver';

  @override
  String get catSolicitudInformacion => 'Solicitud de información';

  @override
  String get catOportunidadLaboral => 'Oportunidad laboral';

  @override
  String get catMentoria => 'Mentoría';

  @override
  String get catNetworking => 'Networking';

  @override
  String get catEvento => 'Evento';

  @override
  String get catColaboracionEmpresarial => 'Colaboración empresarial';

  @override
  String get orientadorTitle => 'Orientador';

  @override
  String get orientadorPhase => 'Fase';

  @override
  String get orientadorCountry => 'País de interés';

  @override
  String get orientadorSector => 'Sector';

  @override
  String get orientadorHint =>
      'Ej.: Termino la beca en Berlín y quiero preparar las entrevistas de Fase II…';

  @override
  String get orientadorSubmit => 'Pedir orientación';

  @override
  String get orientadorLoading => 'Buscando…';

  @override
  String get orientadorSteps => 'Pasos recomendados';

  @override
  String get orientadorAlumni => 'Alumni con quien hablar';

  @override
  String orientadorRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Te quedan $count consultas hoy',
      one: 'Te queda 1 consulta hoy',
    );
    return '$_temp0';
  }

  @override
  String get orientadorRateLimited => 'Has alcanzado el límite de consultas de hoy. Vuelve mañana.';

  @override
  String get profileTrajectory => 'Trayectoria';

  @override
  String get profileAbout => 'Sobre mí';

  @override
  String get profileEdit => 'Editar perfil';

  @override
  String get profileSendMessage => 'Enviar mensaje';

  @override
  String get profilePosts => 'Publicaciones';

  @override
  String get profileCurrent => 'Actualidad';

  @override
  String get profileBlock => 'Bloquear';

  @override
  String get profileUnblock => 'Desbloquear';

  @override
  String profileBlockConfirm(String name) {
    return '¿Bloquear a $name? No podrá ver tu contenido ni escribirte, y dejaréis de seguiros.';
  }

  @override
  String get profileNotAvailable => 'Este perfil no está disponible.';

  @override
  String get fieldName => 'Nombre';

  @override
  String get fieldRole => 'Cargo';

  @override
  String get fieldCompany => 'Empresa';

  @override
  String get fieldPhase => 'Fase';

  @override
  String get fieldCountry => 'País';

  @override
  String get fieldCity => 'Ciudad';

  @override
  String get fieldSector => 'Sector';

  @override
  String get fieldBio => 'Sobre mí';

  @override
  String get fieldFrom => 'Desde';

  @override
  String get fieldTo => 'Hasta';

  @override
  String get addExperience => 'Añadir experiencia';

  @override
  String get editExperience => 'Editar experiencia';

  @override
  String get deleteExperience => 'Eliminar experiencia';

  @override
  String get experienceCurrent => 'Trabajo aquí actualmente';

  @override
  String get experienceEmpty => 'Añade tus puestos para que otros socios conozcan tu trayectoria.';

  @override
  String get choose => 'Elegir';

  @override
  String durationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meses',
      one: '1 mes',
    );
    return '$_temp0';
  }

  @override
  String durationYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count años',
      one: '1 año',
    );
    return '$_temp0';
  }

  @override
  String durationYearsMonths(int years, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years años',
      one: '1 año',
    );
    String _temp1 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months meses',
      one: '1 mes',
    );
    return '$_temp0 y $_temp1';
  }

  @override
  String get changePhoto => 'Cambiar foto';

  @override
  String get cropPhotoTitle => 'Ajusta tu foto';

  @override
  String get cropPhotoHint => 'Arrastra para encuadrar y pellizca para acercar.';

  @override
  String get cropZoom => 'Zoom';

  @override
  String get cropStraighten => 'Enderezar';

  @override
  String get cropRotate => 'Girar 90°';

  @override
  String get cropReset => 'Restablecer';

  @override
  String get usePhoto => 'Usar foto';

  @override
  String get photoFromGallery => 'Elegir de la galería';

  @override
  String get photoFromCamera => 'Hacer una foto';

  @override
  String get imageUnreadable => 'No se pudo leer la imagen. Prueba con otra (JPEG, PNG o WebP).';

  @override
  String get save => 'Guardar';

  @override
  String get saved => 'Cambios guardados';

  @override
  String get cancel => 'Cancelar';

  @override
  String get confirm => 'Confirmar';

  @override
  String get delete => 'Eliminar';

  @override
  String get requiredField => 'Campo obligatorio';

  @override
  String get notificationsTitle => 'Notificaciones';

  @override
  String get notificationsEmpty => 'No tienes notificaciones.';

  @override
  String get markAllRead => 'Marcar todo como leído';

  @override
  String notifFollow(String name) {
    return '$name empezó a seguirte';
  }

  @override
  String notifFollowMany(String name, int others) {
    return '$name y $others más empezaron a seguirte';
  }

  @override
  String notifRecommendation(String name) {
    return '$name recomendó tu publicación';
  }

  @override
  String notifRecommendationMany(String name, int others) {
    return '$name y $others más recomendaron tu publicación';
  }

  @override
  String notifComment(String name) {
    return '$name comentó tu publicación';
  }

  @override
  String notifCommentMany(String name, int others) {
    return '$name y $others más comentaron tu publicación';
  }

  @override
  String notifNews(String title) {
    return 'Novedad: $title';
  }

  @override
  String get notifGeneric => 'Tienes novedades';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsNotifications => 'Preferencias de notificación';

  @override
  String get settingsPrivacy => 'Privacidad';

  @override
  String get settingsExport => 'Exportar mis datos';

  @override
  String get settingsExportDone => 'Tus datos están listos para compartir o guardar.';

  @override
  String get settingsDelete => 'Borrar mi cuenta';

  @override
  String get settingsDeleteBody =>
      'Se borrarán tu perfil, publicaciones, comentarios, mensajes enviados, imágenes y preferencias. No se puede deshacer. Escribe BORRAR MI CUENTA para confirmar.';

  @override
  String get settingsDeleteConfirmWord => 'BORRAR MI CUENTA';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsBlocked => 'Personas bloqueadas';

  @override
  String settingsVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get prefPushMessages => 'Mensajes';

  @override
  String get prefPushSocial => 'Seguidores, recomendaciones y comentarios';

  @override
  String get prefPushEvents => 'Eventos de mis clubs';

  @override
  String get prefPushNews => 'Novedades de la asociación';

  @override
  String get prefEmailConsent => 'Acepto recibir comunicaciones por email de ICEX Alumni';

  @override
  String get prefEmailNews => 'Novedades por email';

  @override
  String get prefEmailDigest => 'Resumen semanal por email';

  @override
  String get prefPushSection => 'Notificaciones push';

  @override
  String get prefEmailSection => 'Email';

  @override
  String get privacyIntro => 'Elige quién ve cada dato de tu perfil.';

  @override
  String get privacyEveryone => 'Todos los socios';

  @override
  String get privacyFollowers => 'Solo mis seguidores';

  @override
  String get privacyOnlyMe => 'Solo yo';

  @override
  String get privacyLocation => 'Ubicación en el mapa';

  @override
  String get privacySuggestions => 'Aparecer en sugerencias y en el Orientador';

  @override
  String get errorGeneric => 'Algo ha fallado. Inténtalo de nuevo.';

  @override
  String get errorNetwork => 'Sin conexión. Mostramos lo último guardado.';

  @override
  String get errorForbidden => 'No tienes permiso para hacer esto.';

  @override
  String get errorNotFound => 'No encontrado.';

  @override
  String get retry => 'Reintentar';

  @override
  String get loading => 'Cargando…';

  @override
  String get emptyFeed => 'Sigue a otros alumni para ver aquí sus publicaciones.';

  @override
  String get coldStartTitle => 'Te damos la bienvenida a la red';

  @override
  String get coldStartBody =>
      'Sigue a personas que conozcas o que te interesen: sus publicaciones aparecerán aquí. Mientras, esto es lo que se mueve en la comunidad.';

  @override
  String get highlightsTitle => 'Destacado en la comunidad';

  @override
  String get highlightsSubtitle => 'De alumni a los que aún no sigues';

  @override
  String get highlightsHide => 'Ocultar destacados';

  @override
  String get highlightsHidden =>
      'No volverás a ver los destacados. Puedes recuperarlos en Ajustes.';

  @override
  String get settingsShowHighlights => 'Destacado en la comunidad';

  @override
  String get settingsShowHighlightsHint =>
      'Publicaciones de alumni a los que aún no sigues, cuando tu feed tiene poco';

  @override
  String completionTitle(int percent) {
    return 'Tu perfil está al $percent %';
  }

  @override
  String get completionWhy =>
      'Con un perfil completo te encuentran antes y las sugerencias aciertan más.';

  @override
  String get completionPhoto => 'Foto';

  @override
  String get completionPosition => 'Puesto y empresa';

  @override
  String get completionLocation => 'Ciudad';

  @override
  String get completionSector => 'Sector';

  @override
  String get completionBio => 'Sobre ti';

  @override
  String get completionExperience => 'Trayectoria';

  @override
  String get timeNow => 'ahora';

  @override
  String timeMinutes(int n) {
    return 'hace $n min';
  }

  @override
  String timeHours(int n) {
    return 'hace $n h';
  }

  @override
  String get timeYesterday => 'ayer';

  @override
  String timeDays(int n) {
    return 'hace $n días';
  }

  @override
  String get reportTitle => 'Denunciar contenido';

  @override
  String get reportSpam => 'Spam';

  @override
  String get reportHarassment => 'Acoso';

  @override
  String get reportInappropriate => 'Contenido inapropiado';

  @override
  String get reportPersonalData => 'Datos personales';

  @override
  String get reportImpersonation => 'Suplantación';

  @override
  String get reportOther => 'Otro motivo';

  @override
  String get reportThanks => 'Gracias. El equipo de moderación lo revisará.';

  @override
  String get close => 'Cerrar';

  @override
  String get moreOptions => 'Más opciones';

  @override
  String get copyText => 'Copiar texto';

  @override
  String get copied => 'Copiado';

  @override
  String get chatMute => 'Silenciar avisos';

  @override
  String get chatUnmute => 'Activar avisos';

  @override
  String get chatMuted => 'Conversación silenciada. No recibirás avisos de sus mensajes.';

  @override
  String get chatUnmuted => 'Avisos activados';

  @override
  String get chatViewProfile => 'Ver perfil';

  @override
  String get commentDelete => 'Eliminar comentario';

  @override
  String get commentDeleted => 'Comentario eliminado';

  @override
  String viewProfileOf(String name) {
    return 'Ver el perfil de $name';
  }

  @override
  String get deletePostBody =>
      'La publicación desaparecerá de tu perfil y del feed. No se puede deshacer.';

  @override
  String get shareInNetworkHint => 'Añade tu opinión (opcional)';

  @override
  String get sharedDone => 'Compartido en tu red';

  @override
  String get shareDefaultText => 'Comparto esta publicación';

  @override
  String get composeTitle => 'Crear publicación';

  @override
  String get composeHint => '¿Qué quieres compartir con la comunidad ICEX Alumni?';

  @override
  String get composeEventHint => 'Describe el plan: qué haréis, horario, qué llevar, cómo llegar…';

  @override
  String get composeOfferHint =>
      'Describe la oferta: puesto, requisitos, condiciones y cómo aplicar…';

  @override
  String get composeNewsHint =>
      'Escribe la novedad de la asociación. La verá todo el mundo en su Inicio y en Novedades.';

  @override
  String get composeEventTitle => 'Título del evento';

  @override
  String get composeOfferTitle => 'Puesto u oferta';

  @override
  String get composeNewsTitle => 'Título de la novedad';

  @override
  String get composeEventDate => 'Fecha y hora';

  @override
  String get composeEventPlace => 'Lugar (o «Online»)';

  @override
  String get composeOfferPlace => 'Ciudad o remoto';

  @override
  String get composeAllowSignup => 'Permitir apuntarse';

  @override
  String get composeAllowSignupEvent => 'Los socios pulsan «Me apunto» y tú ves la lista.';

  @override
  String get composeAllowSignupOffer => 'Los socios muestran interés y tú ves quiénes son.';

  @override
  String get composeSeats => 'Plazas (opcional)';

  @override
  String get composeSeatsHelp => 'Déjalo vacío si no hay límite.';

  @override
  String get activitySignup => 'Me apunto';

  @override
  String get activityInterest => 'Me interesa';

  @override
  String get activityGoing => 'Te has apuntado';

  @override
  String get activityInterested => 'Has mostrado interés';

  @override
  String get activityNotGoing => 'Ya no voy';

  @override
  String get activityNotInterested => 'Retirar';

  @override
  String get activityFull => 'Completo';

  @override
  String get activityStarted => 'Ya ha empezado';

  @override
  String activitySignedUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas apuntadas',
      one: '1 persona apuntada',
      zero: 'Nadie apuntado todavía',
    );
    return '$_temp0';
  }

  @override
  String activitySeatsLeft(int left, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      left,
      locale: localeName,
      other: 'Quedan $left plazas',
      one: 'Queda 1 plaza',
      zero: 'Sin plazas libres',
    );
    return '$_temp0 de $total';
  }

  @override
  String activitySeeSignups(int count) {
    return 'Ver inscritos ($count)';
  }

  @override
  String get activitySignupsTitle => 'Inscritos';

  @override
  String get activitySignupsEmpty => 'Todavía no se ha apuntado nadie.';

  @override
  String get afterPhotosTitle => 'Fotos del después';

  @override
  String get uploading => 'Subiendo fotos…';

  @override
  String get afterPhotosAdd => 'Añadir fotos del después';

  @override
  String afterPhotosCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos del después',
      one: '1 foto del después',
    );
    return '$_temp0';
  }

  @override
  String get composeDiscardTitle => '¿Descartar la publicación?';

  @override
  String get composeDiscardBody => 'Perderás lo que has escrito.';

  @override
  String get keepEditing => 'Seguir editando';

  @override
  String get discard => 'Descartar';

  @override
  String get removePhoto => 'Quitar foto';

  @override
  String get composerEvent => 'Evento';

  @override
  String get composerPublished => 'Publicado';

  @override
  String get exploreNetwork => 'Explorar la red';

  @override
  String get seeAll => 'Ver todo';

  @override
  String get dismiss => 'Descartar';

  @override
  String get postTitle => 'Publicación';

  @override
  String get profileNoPosts => 'Aún no hay publicaciones.';

  @override
  String get followsYou => 'Te sigue';

  @override
  String get postsLabel => 'publicaciones';

  @override
  String profileBlocked(String name) {
    return 'Has bloqueado a $name';
  }

  @override
  String get today => 'Hoy';

  @override
  String get yesterday => 'Ayer';

  @override
  String get messageFailedTapRetry => 'No enviado · toca para reintentar';

  @override
  String get noConversationsFilter => 'No hay conversaciones en esta categoría.';

  @override
  String get clearSearch => 'Borrar búsqueda';

  @override
  String get filters => 'Filtros';

  @override
  String get directoryGroups => 'Grupos de alumni';

  @override
  String get clearFilters => 'Quitar filtros';

  @override
  String get showResults => 'Ver resultados';

  @override
  String get notificationsNew => 'Nuevas';

  @override
  String get notificationsEarlier => 'Anteriores';

  @override
  String get change => 'Cambiar';

  @override
  String get unsavedChangesTitle => '¿Descartar los cambios?';

  @override
  String get unsavedChangesBody => 'Tienes cambios sin guardar en tu perfil.';

  @override
  String get loginFeatureWorld => 'Encuentra alumni en cualquier país';

  @override
  String get loginFeaturePromo => 'Conecta con tu promoción y tu club';

  @override
  String get loginFeatureOpportunities => 'Descubre ofertas, mentorías y eventos';

  @override
  String get loginNotMember => '¿Aún no eres socio?';

  @override
  String get loginJoin => 'Hazte socio';

  @override
  String get accessDeniedOtherAccount => 'Entrar con otra cuenta';

  @override
  String linkOpenError(String url) {
    return 'No se pudo abrir $url';
  }

  @override
  String get devLoginTitle => 'Modo desarrollo';

  @override
  String get devLoginHint =>
      'Entra directamente como una cuenta de prueba, sin navegador. No aparece en producción.';

  @override
  String get readMore => 'Leer más';

  @override
  String get showLess => 'Mostrar menos';

  @override
  String homeGreeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get homeSubtitle => 'Lo último de tu red ICEX Alumni';

  @override
  String get orientadorIntro =>
      'Elige tu situación y te proponemos pasos concretos y alumni con quienes hablar.';

  @override
  String get orientadorQuestion => '¿En qué te podemos orientar?';

  @override
  String get orientadorContext => 'Tu situación';

  @override
  String get newsEmpty => 'Todavía no hay comunicados de la asociación.';

  @override
  String get betaBadge => 'BETA';

  @override
  String get betaSubtitle =>
      'Estás probando la beta de la red profesional de ICEX Alumni. Crea tu cuenta y cuéntanos qué te parece.';

  @override
  String get betaCreateAccount => 'Crear cuenta';

  @override
  String get betaHaveAccount => 'Ya tengo cuenta';

  @override
  String get betaPrivacyNote =>
      'Beta abierta: no hace falta ser socio. Más adelante podrás vincular tu cuenta de ICEX Alumni.';

  @override
  String get guestSubtitle =>
      'Estás probando la beta de la red profesional de ICEX Alumni. No necesitas cuenta: escribe tu nombre y entra.';

  @override
  String get guestNameLabel => 'Tu nombre (lo verán los demás probadores)';

  @override
  String get guestNameTooShort => 'Escribe al menos 2 caracteres';

  @override
  String get guestEnter => 'Entrar a la beta';

  @override
  String get guestNote =>
      'Beta de prueba sin cuenta. Tu perfil vive solo en este móvil: si cierras sesión o desinstalas la app, no podrás recuperarlo. No publiques datos personales ni confidenciales.';

  @override
  String get authErrGuestClosed => 'La beta de prueba no está abierta en este momento.';

  @override
  String get guestSignOutTitle => '¿Salir de la beta?';

  @override
  String get guestSignOutBody =>
      'Entraste sin cuenta, así que no podrás volver a este perfil: al entrar de nuevo se creará uno nuevo.';

  @override
  String get guestSignOutConfirm => 'Salir';

  @override
  String get authEmail => 'Correo electrónico';

  @override
  String get authPassword => 'Contraseña';

  @override
  String get authPasswordHint => 'Mínimo 8 caracteres';

  @override
  String get authName => 'Nombre y apellidos';

  @override
  String get authPromo => 'Promoción ICEX (opcional, si eres alumni)';

  @override
  String get authPromoNone => 'Sin promoción';

  @override
  String get authShowPassword => 'Mostrar contraseña';

  @override
  String get authHidePassword => 'Ocultar contraseña';

  @override
  String get authAcceptPrivacy => 'He leído y acepto la política de privacidad';

  @override
  String get authReadPrivacy => 'Leer la política de privacidad';

  @override
  String get authSignInTitle => 'Entrar';

  @override
  String get authSignInButton => 'Entrar';

  @override
  String get authSignUpTitle => 'Crear cuenta';

  @override
  String get authSignUpButton => 'Crear mi cuenta';

  @override
  String get authForgot => '¿Has olvidado tu contraseña?';

  @override
  String get authNoAccount => '¿No tienes cuenta? Crear una';

  @override
  String get authHaveAccount => '¿Ya tienes cuenta? Entrar';

  @override
  String get authInvalidEmail => 'Escribe un correo válido';

  @override
  String get authShortPassword => 'La contraseña debe tener al menos 8 caracteres';

  @override
  String get authNameRequired => 'Escribe tu nombre (mínimo 2 letras)';

  @override
  String get authMustAcceptPrivacy => 'Tienes que aceptar la política de privacidad';

  @override
  String get authErrInvalidCredentials => 'Correo o contraseña incorrectos.';

  @override
  String get authErrUserExists =>
      'Ya hay una cuenta con este correo. Prueba a entrar o a recuperar la contraseña.';

  @override
  String get authErrWeakPassword =>
      'La contraseña es demasiado débil. Usa al menos 8 caracteres y mezcla letras y números.';

  @override
  String get authErrRateLimit =>
      'Demasiados intentos seguidos. Espera unos minutos y vuelve a probar.';

  @override
  String get authErrSignupClosed => 'El registro está cerrado en este momento.';

  @override
  String get authErrSamePassword => 'La contraseña nueva tiene que ser distinta de la anterior.';

  @override
  String get authForgotTitle => 'Recuperar contraseña';

  @override
  String get authForgotIntro =>
      'Te enviaremos un correo con un enlace para elegir una contraseña nueva.';

  @override
  String get authForgotSend => 'Enviar enlace';

  @override
  String get authForgotSent =>
      'Si hay una cuenta con ese correo, te acabamos de enviar el enlace. Ábrelo desde este móvil.';

  @override
  String get authCheckEmailTitle => 'Revisa tu correo';

  @override
  String authCheckEmailBody(String email) {
    return 'Te hemos enviado un enlace a $email. Ábrelo desde este móvil para activar tu cuenta.';
  }

  @override
  String get authCheckEmailSpam => '¿No llega? Mira en la carpeta de correo no deseado.';

  @override
  String get authResend => 'Reenviar el correo';

  @override
  String get authResent => 'Correo reenviado.';

  @override
  String get authConfirmedSignIn => 'Ya lo he confirmado: entrar';

  @override
  String get authBack => 'Volver';

  @override
  String get authNewPasswordTitle => 'Elige una contraseña nueva';

  @override
  String get authNewPasswordButton => 'Guardar y entrar';

  @override
  String get authRepeatPassword => 'Repite la contraseña';

  @override
  String get authPasswordsDontMatch => 'Las contraseñas no coinciden';

  @override
  String get settingsFeedback => 'Enviar comentarios de la beta';

  @override
  String get settingsPrivacyPolicy => 'Política de privacidad';

  @override
  String get editPromo => 'Promoción ICEX';

  @override
  String get editPromoHelp => 'Si eres alumni, indica tu promoción. Aparecerá en tu perfil.';

  @override
  String get navGames => 'Pasatiempos';

  @override
  String get gamesTitle => 'Pasatiempos';

  @override
  String get gamesSubtitle => 'Un rato de ingenio al día con tu red';

  @override
  String gamesProgress(int done, int total) {
    return '$done de $total hechos';
  }

  @override
  String gamesStreak(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días seguidos',
      one: '1 día seguido',
    );
    return '$_temp0';
  }

  @override
  String get gamesStreakNone => 'Empieza hoy tu racha';

  @override
  String gamesBestStreak(int days) {
    return 'Mejor racha: $days';
  }

  @override
  String get gamesPlay => 'Jugar';

  @override
  String get gamesContinue => 'Continuar';

  @override
  String get gamesPlayAgain => 'Otra partida';

  @override
  String get gamesPendingSend => 'Pendiente de enviar';

  @override
  String get gamesThemeBadge => 'Internacionalización';

  @override
  String gamesFollowedPlayed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas de tu red han jugado',
      one: '1 persona de tu red ha jugado',
    );
    return '$_temp0';
  }

  @override
  String get gamesBeFirst => 'Sé el primero de tu red';

  @override
  String get gamesRanking => 'Ranking de tu red';

  @override
  String get gamesRankingSubtitle => 'Tú y las personas que sigues';

  @override
  String get gamesRankingToday => 'Hoy';

  @override
  String get gamesRankingWeek => 'Esta semana';

  @override
  String get gamesRankingAll => 'Todos';

  @override
  String get gamesRankingEmpty => 'Cuando las personas que sigues jueguen, aparecerán aquí.';

  @override
  String get gamesRankingSeeAll => 'Ver ranking';

  @override
  String get gamesYou => 'Tú';

  @override
  String gamesPoints(int points) {
    return '$points pts';
  }

  @override
  String get gamesMissions => 'Misiones de la semana';

  @override
  String get gamesMissionsHint =>
      'Pequeños retos opcionales. Nunca te enviaremos avisos por ellas.';

  @override
  String get gamesMissionDone => 'Conseguida';

  @override
  String get gamesSettings => 'Ajustes de pasatiempos';

  @override
  String get gamesShowOnHome => 'Mostrar en Inicio';

  @override
  String get gamesShowMissions => 'Mostrar misiones semanales';

  @override
  String get gamesShowInRanking => 'Aparecer en el ranking de mi red';

  @override
  String get gamesShowInRankingHelp => 'Si lo desactivas, tus resultados solo los ves tú.';

  @override
  String get gamesOffline =>
      'Sin conexión: puedes jugar y enviaremos tu resultado al volver la red.';

  @override
  String gamesChallengedBy(String name, String game) {
    return '$name te reta en $game';
  }

  @override
  String get gamesHomeTitle => 'Pasatiempos de hoy';

  @override
  String get gamesHomeHide => 'Ocultar de Inicio';

  @override
  String get gamesHomeHidden => 'Oculto. Puedes volver a mostrarlo desde Pasatiempos.';

  @override
  String get gamesHelp => 'Cómo se juega';

  @override
  String get gamesHelpOk => 'Entendido';

  @override
  String get gamesReset => 'Empezar de nuevo';

  @override
  String get gamesStale => 'Este pasatiempo era de otro día. Ya tienes los de hoy.';

  @override
  String get gamesTime => 'Tiempo';

  @override
  String get gamesScore => 'Puntos';

  @override
  String get gamesPosition => 'En tu red';

  @override
  String gamesPositionValue(int pos, int total) {
    return '$pos.º de $total';
  }

  @override
  String get gamesSolvedTitle => '¡Resuelto!';

  @override
  String get gamesFailedTitle => '¡Casi!';

  @override
  String get gamesGameOver => 'Fin de la partida';

  @override
  String get gamesShareFeed => 'Compartir en el feed';

  @override
  String get gamesShareOut => 'Enviar';

  @override
  String get gamesChallenge => 'Retar';

  @override
  String get gamesChallengeTitle => 'Reta a tu red';

  @override
  String get gamesChallengeHint => 'Les llegará un aviso para jugar el de hoy.';

  @override
  String gamesChallengeSend(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Retar a $count personas',
      one: 'Retar a 1 persona',
    );
    return '$_temp0';
  }

  @override
  String gamesChallengeSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count retos enviados',
      one: 'Reto enviado',
      zero: 'Ya habían jugado todos',
    );
    return '$_temp0';
  }

  @override
  String get gamesChallengeEmpty => 'Sigue a alguien para poder retarle.';

  @override
  String get gamesSavedOffline => 'Guardado. Lo enviaremos cuando vuelva la conexión.';

  @override
  String get gamesComeBack => 'Mañana habrá uno nuevo.';

  @override
  String get gamesClose => 'Cerrar';

  @override
  String gamesNumber(int n) {
    return 'n.º $n';
  }

  @override
  String get gameSedes => 'Sedes';

  @override
  String get gameSedesTagline => 'Una oficina por región';

  @override
  String get gameSedesHelp =>
      'Abre una Oficina Comercial en cada fila, en cada columna y en cada región de color.\n\nDos oficinas nunca pueden tocarse, ni siquiera en diagonal.\n\nToca una vez para marcar ✕ (descartada) y otra para colocar la oficina. Arrastra para marcar varias ✕ seguidas.';

  @override
  String get gameCrucigrama => 'Crucigrama';

  @override
  String get gameCrucigramaTagline => 'Comercio exterior en palabras';

  @override
  String get gameCrucigramaHelp =>
      'Toca una casilla y escribe. Toca otra vez la misma casilla para cambiar entre horizontal y vertical.\n\nCada palabra se pone en verde cuando es correcta. Sin tildes: la Ñ sí cuenta.';

  @override
  String get gameSudoku => 'Sudoku';

  @override
  String get gameSudokuTagline => 'Lógica con números';

  @override
  String get gameSudokuHelp =>
      'Completa el tablero para que cada fila, cada columna y cada caja tengan todos los números sin repetir.\n\nActiva «Notas» para apuntar candidatos a lápiz.';

  @override
  String get gameMercado => '¿Qué mercado es?';

  @override
  String get gameMercadoTagline => 'Adivina el país con pistas';

  @override
  String get gameMercadoHelp =>
      'Adivina el país del día. Empiezas con una pista y cada fallo descubre la siguiente.\n\nCuantas menos pistas necesites, más puntos.';

  @override
  String get gameMemoria => 'Memoria';

  @override
  String get gameMemoriaTagline => 'Cada país con su capital';

  @override
  String get gameMemoriaHelp =>
      'Da la vuelta a dos cartas: si son un país y su capital, se quedan descubiertas.\n\nCuantos menos movimientos, más puntos. Puedes jugar las veces que quieras: cuenta la mejor.';

  @override
  String get gameSerpiente => 'Serpiente';

  @override
  String get gameSerpienteTagline => 'Come, crece y no choques';

  @override
  String get gameSerpienteHelp =>
      'Desliza el dedo para girar. Come para crecer y no choques con los bordes, los obstáculos ni contigo.\n\nPuedes jugar las veces que quieras: cuenta tu mejor partida del día.';

  @override
  String sedesPlaced(int placed, int total) {
    return '$placed de $total oficinas';
  }

  @override
  String get sedesConflict => 'Hay oficinas que se pisan: misma fila, columna, región o tocándose.';

  @override
  String sedesCellLabel(int row, int col, int region) {
    return 'Fila $row, columna $col, región $region';
  }

  @override
  String get sedesMarkSede => 'oficina';

  @override
  String get sedesMarkCross => 'descartada';

  @override
  String get sedesMarkEmpty => 'vacía';

  @override
  String get sudokuNotes => 'Notas';

  @override
  String get sudokuErase => 'Borrar';

  @override
  String sudokuCellLabel(int row, int col) {
    return 'Fila $row, columna $col';
  }

  @override
  String get crosswordAcross => 'Horizontal';

  @override
  String get crosswordDown => 'Vertical';

  @override
  String crosswordWords(int solved, int total) {
    return '$solved de $total palabras';
  }

  @override
  String mercadoHint(int n) {
    return 'Pista $n';
  }

  @override
  String get mercadoGuessHint => 'Escribe un país';

  @override
  String get mercadoTry => 'Probar';

  @override
  String mercadoTriesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Te quedan $count intentos',
      one: 'Te queda 1 intento',
    );
    return '$_temp0';
  }

  @override
  String mercadoAnswer(String country) {
    return 'Era $country';
  }

  @override
  String get mercadoAlready => 'Ya lo has probado';

  @override
  String get mercadoUnknown => 'Elige un país de la lista';

  @override
  String memoryMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count movimientos',
      one: '1 movimiento',
    );
    return '$_temp0';
  }

  @override
  String memoryPairs(int found, int total) {
    return '$found de $total parejas';
  }

  @override
  String memoryCardHidden(int n) {
    return 'Carta $n, boca abajo';
  }

  @override
  String get snakeStart => 'Toca para empezar';

  @override
  String get snakeSwipe => 'Desliza para girar';

  @override
  String snakeBest(int points) {
    return 'Tu mejor hoy: $points';
  }

  @override
  String snakeScore(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: '$points piezas',
      one: '1 pieza',
    );
    return '$_temp0';
  }

  @override
  String get snakePaused => 'En pausa';

  @override
  String notifShared(String name) {
    return '$name compartió tu publicación';
  }

  @override
  String notifSharedMany(String name, int others) {
    return '$name y $others más compartieron tu publicación';
  }

  @override
  String notifChallenge(String name, String game) {
    return '$name te reta en $game';
  }

  @override
  String notifChallengeMany(String name, int others, String game) {
    return '$name y $others más te retan en $game';
  }

  @override
  String notifChallengeWon(String name, String game) {
    return '$name ha superado tu marca en $game';
  }

  @override
  String notifChallengeLost(String name, String game) {
    return '$name ha jugado $game: sigues por delante';
  }

  @override
  String notifEventSignup(String name, String title) {
    return '$name se ha apuntado a «$title»';
  }

  @override
  String notifEventSignupMany(String name, int others, String title) {
    return '$name y $others más se han apuntado a «$title»';
  }

  @override
  String notifEventSpot(String title) {
    return '¡Tienes plaza en «$title»!';
  }

  @override
  String notifClubMember(String name, String club) {
    return '$name se ha unido a $club';
  }

  @override
  String notifClubMemberMany(String name, int others, String club) {
    return '$name y $others más se han unido a $club';
  }

  @override
  String notifClubRequest(String name, String club) {
    return '$name quiere entrar en $club';
  }

  @override
  String notifClubRequestMany(String name, int others, String club) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '$others personas más',
      one: '1 persona más',
    );
    return '$name y $_temp0 quieren entrar en $club';
  }

  @override
  String notifClubAccepted(String club) {
    return 'Ya eres miembro de $club';
  }

  @override
  String alertMessageFrom(String name) {
    return '$name te ha escrito';
  }

  @override
  String get alertOpen => 'Abrir';

  @override
  String get prefPushGames => 'Retos de pasatiempos';

  @override
  String get prefSounds => 'Sonidos';

  @override
  String get prefSoundsHelp =>
      'Al enviar un mensaje, recomendar, apuntarte o terminar un pasatiempo. Respetan el modo silencio.';

  @override
  String get prefInAppAlerts => 'Avisos dentro de la app';

  @override
  String get prefInAppAlertsHelp =>
      'Mientras usas la app, un aviso discreto cuando alguien interactúa contigo.';

  @override
  String get linkCopied => 'Enlace copiado';

  @override
  String get shareExternalHint =>
      'Envía un enlace con vista previa por WhatsApp, LinkedIn, correo…';

  @override
  String get copyLink => 'Copiar enlace';

  @override
  String get savePost => 'Guardar';

  @override
  String get savePostHint => 'Para leerla después en «Guardados». Solo lo ves tú.';

  @override
  String get unsavePost => 'Quitar de guardados';

  @override
  String get postSaved => 'Guardada. La tienes en «Guardados».';

  @override
  String get postUnsaved => 'Quitada de guardados';

  @override
  String shareTitleEvent(String title, String name) {
    return '$title · evento de $name en ICEX Atlas';
  }

  @override
  String shareTitleJob(String title, String name) {
    return '$title · oferta de $name en ICEX Atlas';
  }

  @override
  String shareTitleNews(String title) {
    return '$title · ICEX Alumni';
  }

  @override
  String shareTitlePost(String name) {
    return 'Publicación de $name en ICEX Atlas';
  }

  @override
  String shareTitleProfile(String name) {
    return '$name en ICEX Atlas';
  }

  @override
  String shareTitleClub(String name) {
    return '$name · club de ICEX Alumni';
  }

  @override
  String notifMention(String name) {
    return '$name te mencionó en una publicación';
  }

  @override
  String notifMentionMany(String name, int others) {
    return '$name y $others más te mencionaron en publicaciones';
  }

  @override
  String get mentionSomeone => 'Mencionar a alguien o a un club';

  @override
  String get mentionNoResults => 'Nadie con ese nombre. Sigue escribiendo o borra la @.';

  @override
  String get mentionInYourNetwork => 'Tu red';

  @override
  String get savedTitle => 'Guardados';

  @override
  String get savedSubtitle =>
      'Publicaciones, ofertas y eventos para leer después. Solo los ves tú.';

  @override
  String get savedEmpty => 'Aún no has guardado nada. Toca ⋯ en una publicación y elige «Guardar».';

  @override
  String get contactTitle => 'Información de contacto';

  @override
  String get contactEdit => 'Editar contacto';

  @override
  String get contactEmpty => 'No comparte datos de contacto contigo.';

  @override
  String get contactEmptySelf =>
      'Añade tu email, teléfono, LinkedIn o web para que otros alumni puedan contactarte.';

  @override
  String get contactEmail => 'Email';

  @override
  String get contactPhone => 'Teléfono';

  @override
  String get contactWeb => 'Web';

  @override
  String get contactPrivacyHint =>
      'Por defecto, el email y el teléfono solo los ven quienes te siguen. Lo cambias en Ajustes › Privacidad.';

  @override
  String get contactLinkedinHint => 'Por ejemplo, linkedin.com/in/tu-nombre';

  @override
  String get contactInvalidEmail => 'Escribe un email válido';

  @override
  String get contactInvalidPhone =>
      'Escribe un teléfono válido (con prefijo si es de fuera de España)';

  @override
  String get contactInvalidLinkedin => 'Pega el enlace de tu perfil de LinkedIn';

  @override
  String get contactInvalidWeb => 'Escribe una dirección web válida';

  @override
  String notifMentionComment(String name) {
    return '$name te mencionó en un comentario';
  }

  @override
  String notifReply(String name) {
    return '$name también comentó en una publicación que comentaste';
  }

  @override
  String notifReplyMany(String name, int others) {
    return '$name y $others más también comentaron en una publicación que comentaste';
  }

  @override
  String notifNetworkPost(String name, String excerpt) {
    return '$name ha publicado: «$excerpt»';
  }

  @override
  String notifNetworkPostPlain(String name) {
    return '$name ha publicado algo nuevo';
  }

  @override
  String notifClubPost(String name, String club) {
    return '$name ha publicado en $club';
  }

  @override
  String notifClubPostMany(String name, int others, String club) {
    return '$name y $others más han publicado en $club';
  }

  @override
  String notifEventNew(String club, String title) {
    return 'Nuevo evento en $club: «$title»';
  }

  @override
  String notifEventReminder(String title) {
    return '«$title» es pronto: no te lo pierdas';
  }

  @override
  String get prefPushNetwork => 'Publicaciones de tu red y tus clubs';

  @override
  String get prefPushNetworkHelp => 'Cuando alguien a quien sigues o un club tuyo publica algo';

  @override
  String get chatReply => 'Responder';

  @override
  String chatReplyingTo(String name) {
    return 'Respondiendo a $name';
  }

  @override
  String get chatReplyCancel => 'Cancelar respuesta';

  @override
  String chatQuotedMessage(String name, String text) {
    return 'Mensaje citado de $name: $text';
  }

  @override
  String get chatYou => 'Tú';

  @override
  String get orientadorChatTitle => 'Pregunta al orientador';

  @override
  String get orientadorChatCta => 'Cuéntale tu caso a la IA';

  @override
  String get orientadorChatCtaSubtitle =>
      'Haz preguntas más concretas y conversa con el orientador.';

  @override
  String get orientadorChatNew => 'Nueva conversación';

  @override
  String get orientadorChatHint => 'Escribe tu pregunta…';

  @override
  String get orientadorChatIntro =>
      'Cuéntame tu situación con tus palabras y te ayudo a ordenar los siguientes pasos. Las respuestas son orientativas.';

  @override
  String get orientadorChatExample1 => '¿Cómo preparo la entrevista de Fase II?';

  @override
  String get orientadorChatExample2 =>
      'Quiero cambiar de sector al acabar la beca, ¿por dónde empiezo?';

  @override
  String get orientadorChatExample3 => '¿Qué debo saber antes de mudarme a mi país de destino?';

  @override
  String get orientadorChatThinking => 'El orientador está escribiendo…';

  @override
  String get searchIntro =>
      'Dime qué necesitas y te recomiendo publicaciones de la comunidad. Después, afina hasta dar con ello.';

  @override
  String get searchHint => 'Ej.: prácticas en México';

  @override
  String get searchHintRefine => 'Añade algo más para afinar…';

  @override
  String get searchSend => 'Buscar';

  @override
  String get searchRestart => 'Empezar de nuevo';

  @override
  String searchRemove(String criterion) {
    return 'Quitar «$criterion»';
  }

  @override
  String searchFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'He encontrado $count publicaciones.',
      one: 'He encontrado 1 publicación.',
    );
    return '$_temp0';
  }

  @override
  String get searchRefine => '¿Afinamos?';

  @override
  String get searchEmpty =>
      'No hay publicaciones con todo eso. Quita algún filtro o prueba con otras palabras.';

  @override
  String get searchNotUnderstood => 'Necesito alguna pista más: un país, un sector, un tema…';

  @override
  String get searchExamples => 'Prueba con';

  @override
  String get searchExample1 => 'Ofertas en Alemania';

  @override
  String get searchExample2 => 'Eventos de energía';

  @override
  String get searchExample3 => 'Preparar la Fase II';

  @override
  String get searchExample4 => 'Distribuidores en México';

  @override
  String get searchLastDay => 'Desde ayer';

  @override
  String get searchLastWeek => 'Última semana';

  @override
  String get searchLastMonth => 'Último mes';

  @override
  String get searchLastYear => 'Último año';

  @override
  String get searchTypeGeneral => 'Publicaciones generales';

  @override
  String get searchTypeEvent => 'Eventos';

  @override
  String get searchTypeJob => 'Ofertas';

  @override
  String get searchTypeAchievement => 'Logros';

  @override
  String get searchTypeNews => 'Comunicados';

  @override
  String searchFacet(String label, int count) {
    return '$label · $count';
  }
}
