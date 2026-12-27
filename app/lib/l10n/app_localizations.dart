import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('es')];

  /// No description provided for @appTitle.
  ///
  /// In es, this message translates to:
  /// **'ICEX Atlas'**
  String get appTitle;

  /// No description provided for @loginTitle.
  ///
  /// In es, this message translates to:
  /// **'Tu red profesional ICEX'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In es, this message translates to:
  /// **'La comunidad privada de becarios y alumni de todas las promociones.'**
  String get loginSubtitle;

  /// No description provided for @loginButton.
  ///
  /// In es, this message translates to:
  /// **'Entrar con mi cuenta ICEX Alumni'**
  String get loginButton;

  /// No description provided for @loginPrivacyNote.
  ///
  /// In es, this message translates to:
  /// **'Solo para socios verificados de ICEX Alumni. Usamos tu cuenta de la web de la asociación.'**
  String get loginPrivacyNote;

  /// No description provided for @loginInProgress.
  ///
  /// In es, this message translates to:
  /// **'Conectando con ICEX Alumni…'**
  String get loginInProgress;

  /// No description provided for @loginError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar sesión. Inténtalo de nuevo.'**
  String get loginError;

  /// No description provided for @accessDeniedTitle.
  ///
  /// In es, this message translates to:
  /// **'Acceso solo para socios'**
  String get accessDeniedTitle;

  /// No description provided for @accessDeniedBody.
  ///
  /// In es, this message translates to:
  /// **'La cuenta con la que has entrado no figura como socia de ICEX Alumni. Hazte socio en la web de la asociación o entra con otra cuenta.'**
  String get accessDeniedBody;

  /// No description provided for @accessDeniedWeb.
  ///
  /// In es, this message translates to:
  /// **'Hacerme socio de ICEX Alumni'**
  String get accessDeniedWeb;

  /// No description provided for @accessDeniedRetry.
  ///
  /// In es, this message translates to:
  /// **'Volver al inicio'**
  String get accessDeniedRetry;

  /// No description provided for @navHome.
  ///
  /// In es, this message translates to:
  /// **'Inicio'**
  String get navHome;

  /// No description provided for @navNetwork.
  ///
  /// In es, this message translates to:
  /// **'Red'**
  String get navNetwork;

  /// No description provided for @navMap.
  ///
  /// In es, this message translates to:
  /// **'Mapa'**
  String get navMap;

  /// No description provided for @navMessages.
  ///
  /// In es, this message translates to:
  /// **'Mensajes'**
  String get navMessages;

  /// No description provided for @navOrientador.
  ///
  /// In es, this message translates to:
  /// **'Orientador'**
  String get navOrientador;

  /// No description provided for @navNews.
  ///
  /// In es, this message translates to:
  /// **'Novedades'**
  String get navNews;

  /// No description provided for @navProfile.
  ///
  /// In es, this message translates to:
  /// **'Perfil'**
  String get navProfile;

  /// No description provided for @navNotifications.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones'**
  String get navNotifications;

  /// No description provided for @navSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get navSettings;

  /// No description provided for @unreadBadge.
  ///
  /// In es, this message translates to:
  /// **'{count} sin leer'**
  String unreadBadge(int count);

  /// No description provided for @demoBanner.
  ///
  /// In es, this message translates to:
  /// **'Comunidad de demostración · Perfiles, publicaciones, oportunidades y conversaciones ficticios.'**
  String get demoBanner;

  /// No description provided for @homeTitle.
  ///
  /// In es, this message translates to:
  /// **'Inicio · ICEX Atlas'**
  String get homeTitle;

  /// No description provided for @followers.
  ///
  /// In es, this message translates to:
  /// **'Seguidores'**
  String get followers;

  /// No description provided for @following.
  ///
  /// In es, this message translates to:
  /// **'Siguiendo'**
  String get following;

  /// No description provided for @followersEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no tiene seguidores.'**
  String get followersEmpty;

  /// No description provided for @followingEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no sigue a nadie.'**
  String get followingEmpty;

  /// No description provided for @composerHint.
  ///
  /// In es, this message translates to:
  /// **'Comparte una novedad con la red ICEX Alumni…'**
  String get composerHint;

  /// No description provided for @composerPhoto.
  ///
  /// In es, this message translates to:
  /// **'Foto'**
  String get composerPhoto;

  /// No description provided for @composerOffer.
  ///
  /// In es, this message translates to:
  /// **'Oferta'**
  String get composerOffer;

  /// No description provided for @composerPublish.
  ///
  /// In es, this message translates to:
  /// **'Publicar'**
  String get composerPublish;

  /// No description provided for @composerPublishing.
  ///
  /// In es, this message translates to:
  /// **'Publicando…'**
  String get composerPublishing;

  /// No description provided for @composerType.
  ///
  /// In es, this message translates to:
  /// **'Tipo de publicación'**
  String get composerType;

  /// No description provided for @postTypeGeneral.
  ///
  /// In es, this message translates to:
  /// **'General'**
  String get postTypeGeneral;

  /// No description provided for @postTypeEvent.
  ///
  /// In es, this message translates to:
  /// **'Evento'**
  String get postTypeEvent;

  /// No description provided for @postTypeJob.
  ///
  /// In es, this message translates to:
  /// **'Oportunidad laboral'**
  String get postTypeJob;

  /// No description provided for @postTypeAchievement.
  ///
  /// In es, this message translates to:
  /// **'Logro'**
  String get postTypeAchievement;

  /// No description provided for @postTypeOfficial.
  ///
  /// In es, this message translates to:
  /// **'Comunicado de la asociación'**
  String get postTypeOfficial;

  /// No description provided for @recommend.
  ///
  /// In es, this message translates to:
  /// **'Recomendar'**
  String get recommend;

  /// No description provided for @comment.
  ///
  /// In es, this message translates to:
  /// **'Comentar'**
  String get comment;

  /// No description provided for @share.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get share;

  /// No description provided for @send.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get send;

  /// No description provided for @recommendationsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 recomendación} other{{count} recomendaciones}}'**
  String recommendationsCount(int count);

  /// No description provided for @commentsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 comentario} other{{count} comentarios}}'**
  String commentsCount(int count);

  /// No description provided for @sharedFrom.
  ///
  /// In es, this message translates to:
  /// **'Compartido de {name}'**
  String sharedFrom(String name);

  /// No description provided for @commentHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe un comentario…'**
  String get commentHint;

  /// No description provided for @commentsTitle.
  ///
  /// In es, this message translates to:
  /// **'Comentarios'**
  String get commentsTitle;

  /// No description provided for @noComments.
  ///
  /// In es, this message translates to:
  /// **'Sé la primera persona en comentar.'**
  String get noComments;

  /// No description provided for @shareInNetwork.
  ///
  /// In es, this message translates to:
  /// **'Compartir en la red'**
  String get shareInNetwork;

  /// No description provided for @shareExternal.
  ///
  /// In es, this message translates to:
  /// **'Compartir fuera de la app'**
  String get shareExternal;

  /// No description provided for @report.
  ///
  /// In es, this message translates to:
  /// **'Denunciar'**
  String get report;

  /// No description provided for @deletePost.
  ///
  /// In es, this message translates to:
  /// **'Eliminar publicación'**
  String get deletePost;

  /// No description provided for @loadMore.
  ///
  /// In es, this message translates to:
  /// **'Ver más'**
  String get loadMore;

  /// No description provided for @pinned.
  ///
  /// In es, this message translates to:
  /// **'Fijado'**
  String get pinned;

  /// No description provided for @communityStatsTitle.
  ///
  /// In es, this message translates to:
  /// **'La comunidad en cifras'**
  String get communityStatsTitle;

  /// No description provided for @statsAlumni.
  ///
  /// In es, this message translates to:
  /// **'Alumni'**
  String get statsAlumni;

  /// No description provided for @statsActive.
  ///
  /// In es, this message translates to:
  /// **'Activos'**
  String get statsActive;

  /// No description provided for @statsCountries.
  ///
  /// In es, this message translates to:
  /// **'Países'**
  String get statsCountries;

  /// No description provided for @statsPromotions.
  ///
  /// In es, this message translates to:
  /// **'Promociones'**
  String get statsPromotions;

  /// No description provided for @suggestionsTitle.
  ///
  /// In es, this message translates to:
  /// **'Personas que quizá conozcas'**
  String get suggestionsTitle;

  /// No description provided for @newsTitle.
  ///
  /// In es, this message translates to:
  /// **'Novedades de la asociación'**
  String get newsTitle;

  /// No description provided for @newsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 comunicado de la asociación} other{{count} comunicados de la asociación}}'**
  String newsCount(int count);

  /// No description provided for @networkTitle.
  ///
  /// In es, this message translates to:
  /// **'Red de alumni'**
  String get networkTitle;

  /// No description provided for @networkSubtitle.
  ///
  /// In es, this message translates to:
  /// **'{members} miembros · {countries} países · {promos} promociones'**
  String networkSubtitle(int members, int countries, int promos);

  /// No description provided for @tabAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get tabAll;

  /// No description provided for @tabMyPromo.
  ///
  /// In es, this message translates to:
  /// **'Mi promoción ({promo}ª)'**
  String tabMyPromo(int promo);

  /// No description provided for @tabAbroad.
  ///
  /// In es, this message translates to:
  /// **'En el exterior'**
  String get tabAbroad;

  /// No description provided for @tabActive.
  ///
  /// In es, this message translates to:
  /// **'ACTIVO'**
  String get tabActive;

  /// No description provided for @searchDirectoryHint.
  ///
  /// In es, this message translates to:
  /// **'Nombre, promoción, empresa, ciudad…'**
  String get searchDirectoryHint;

  /// No description provided for @searchDirectoryLabel.
  ///
  /// In es, this message translates to:
  /// **'Buscar en el directorio'**
  String get searchDirectoryLabel;

  /// No description provided for @allPromotions.
  ///
  /// In es, this message translates to:
  /// **'Todas las promociones'**
  String get allPromotions;

  /// No description provided for @promotionLabel.
  ///
  /// In es, this message translates to:
  /// **'{promo}ª promoción'**
  String promotionLabel(int promo);

  /// No description provided for @allPhases.
  ///
  /// In es, this message translates to:
  /// **'Todas las fases'**
  String get allPhases;

  /// No description provided for @resultsCount.
  ///
  /// In es, this message translates to:
  /// **'{shown} de {total} resultados'**
  String resultsCount(int shown, int total);

  /// No description provided for @noResults.
  ///
  /// In es, this message translates to:
  /// **'No hay alumni que coincidan con tu búsqueda.'**
  String get noResults;

  /// No description provided for @follow.
  ///
  /// In es, this message translates to:
  /// **'Seguir'**
  String get follow;

  /// No description provided for @followingButton.
  ///
  /// In es, this message translates to:
  /// **'Siguiendo'**
  String get followingButton;

  /// No description provided for @phase0.
  ///
  /// In es, this message translates to:
  /// **'Fase 0'**
  String get phase0;

  /// No description provided for @phase1.
  ///
  /// In es, this message translates to:
  /// **'Fase I'**
  String get phase1;

  /// No description provided for @phase2.
  ///
  /// In es, this message translates to:
  /// **'Fase II'**
  String get phase2;

  /// No description provided for @phaseActive.
  ///
  /// In es, this message translates to:
  /// **'ACTIVO'**
  String get phaseActive;

  /// No description provided for @mapTitle.
  ///
  /// In es, this message translates to:
  /// **'Mapa de la comunidad'**
  String get mapTitle;

  /// No description provided for @mapSubtitle.
  ///
  /// In es, this message translates to:
  /// **'{alumni} alumni · {clubs} clubs en esta vista'**
  String mapSubtitle(int alumni, int clubs);

  /// No description provided for @mapYou.
  ///
  /// In es, this message translates to:
  /// **'Tú'**
  String get mapYou;

  /// No description provided for @feedTabGeneral.
  ///
  /// In es, this message translates to:
  /// **'General'**
  String get feedTabGeneral;

  /// No description provided for @feedTabFollowing.
  ///
  /// In es, this message translates to:
  /// **'Siguiendo'**
  String get feedTabFollowing;

  /// No description provided for @mapScopeAll.
  ///
  /// In es, this message translates to:
  /// **'Toda la comunidad'**
  String get mapScopeAll;

  /// No description provided for @mapScopeNetwork.
  ///
  /// In es, this message translates to:
  /// **'Mi red'**
  String get mapScopeNetwork;

  /// No description provided for @mapNetworkEmpty.
  ///
  /// In es, this message translates to:
  /// **'Nadie de tu red en esta zona. Aleja el mapa o sigue a más gente.'**
  String get mapNetworkEmpty;

  /// No description provided for @mapAddCity.
  ///
  /// In es, this message translates to:
  /// **'Pon tu ciudad y tu país en el perfil para salir en el mapa.'**
  String get mapAddCity;

  /// No description provided for @mapAddCityAction.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get mapAddCityAction;

  /// No description provided for @mapAttributionShow.
  ///
  /// In es, this message translates to:
  /// **'Ver atribución del mapa'**
  String get mapAttributionShow;

  /// No description provided for @mapAttributionHide.
  ///
  /// In es, this message translates to:
  /// **'Ocultar atribución del mapa'**
  String get mapAttributionHide;

  /// No description provided for @mapFilters.
  ///
  /// In es, this message translates to:
  /// **'Filtros'**
  String get mapFilters;

  /// No description provided for @mapShowClubs.
  ///
  /// In es, this message translates to:
  /// **'Mostrar clubs locales'**
  String get mapShowClubs;

  /// No description provided for @mapPhases.
  ///
  /// In es, this message translates to:
  /// **'Fases'**
  String get mapPhases;

  /// No description provided for @mapClusterTitle.
  ///
  /// In es, this message translates to:
  /// **'{count} alumni en esta zona'**
  String mapClusterTitle(int count);

  /// No description provided for @mapZoomIn.
  ///
  /// In es, this message translates to:
  /// **'Acercar para ver más'**
  String get mapZoomIn;

  /// No description provided for @clubMembers.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 miembro} other{{count} miembros}}'**
  String clubMembers(int count);

  /// No description provided for @clubJoin.
  ///
  /// In es, this message translates to:
  /// **'Unirme al club'**
  String get clubJoin;

  /// No description provided for @clubLeave.
  ///
  /// In es, this message translates to:
  /// **'Salir del club'**
  String get clubLeave;

  /// No description provided for @clubUpcoming.
  ///
  /// In es, this message translates to:
  /// **'Próximos eventos'**
  String get clubUpcoming;

  /// No description provided for @clubNoEvents.
  ///
  /// In es, this message translates to:
  /// **'No hay eventos programados.'**
  String get clubNoEvents;

  /// No description provided for @clubsTitle.
  ///
  /// In es, this message translates to:
  /// **'Clubes'**
  String get clubsTitle;

  /// No description provided for @clubsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Grupos locales de alumni: quedadas, afterworks y eventos en tu ciudad.'**
  String get clubsSubtitle;

  /// No description provided for @clubsSearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar por nombre, ciudad o país'**
  String get clubsSearch;

  /// No description provided for @clubsMine.
  ///
  /// In es, this message translates to:
  /// **'Mis clubes'**
  String get clubsMine;

  /// No description provided for @clubsAll.
  ///
  /// In es, this message translates to:
  /// **'Todos los clubes'**
  String get clubsAll;

  /// No description provided for @clubsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay clubes. ¡Crea el primero!'**
  String get clubsEmpty;

  /// No description provided for @clubsNoResults.
  ///
  /// In es, this message translates to:
  /// **'Ningún club coincide con la búsqueda.'**
  String get clubsNoResults;

  /// No description provided for @clubCreate.
  ///
  /// In es, this message translates to:
  /// **'Crear club'**
  String get clubCreate;

  /// No description provided for @clubCreateHelp.
  ///
  /// In es, this message translates to:
  /// **'Serás admin del club: aceptarás a quien pida entrar y podrás nombrar a otros admins.'**
  String get clubCreateHelp;

  /// No description provided for @clubName.
  ///
  /// In es, this message translates to:
  /// **'Nombre del club'**
  String get clubName;

  /// No description provided for @clubCity.
  ///
  /// In es, this message translates to:
  /// **'Ciudad'**
  String get clubCity;

  /// No description provided for @clubCountry.
  ///
  /// In es, this message translates to:
  /// **'País'**
  String get clubCountry;

  /// No description provided for @clubDescription.
  ///
  /// In es, this message translates to:
  /// **'Descripción (qué hacéis, cada cuánto quedáis…)'**
  String get clubDescription;

  /// No description provided for @clubLocation.
  ///
  /// In es, this message translates to:
  /// **'Ubicación en el mapa'**
  String get clubLocation;

  /// No description provided for @clubLocationHelp.
  ///
  /// In es, this message translates to:
  /// **'Toca el mapa para situar el club.'**
  String get clubLocationHelp;

  /// No description provided for @clubLocationMissing.
  ///
  /// In es, this message translates to:
  /// **'Toca el mapa para situar el club'**
  String get clubLocationMissing;

  /// No description provided for @clubApproval.
  ///
  /// In es, this message translates to:
  /// **'Pedir aprobación para entrar'**
  String get clubApproval;

  /// No description provided for @clubApprovalHelp.
  ///
  /// In es, this message translates to:
  /// **'Un admin acepta cada solicitud. Si lo desactivas, cualquiera entra directamente.'**
  String get clubApprovalHelp;

  /// No description provided for @clubRequestJoin.
  ///
  /// In es, this message translates to:
  /// **'Solicitar unirme'**
  String get clubRequestJoin;

  /// No description provided for @clubRequestSent.
  ///
  /// In es, this message translates to:
  /// **'Solicitud enviada'**
  String get clubRequestSent;

  /// No description provided for @clubRequestCancel.
  ///
  /// In es, this message translates to:
  /// **'Retirar solicitud'**
  String get clubRequestCancel;

  /// No description provided for @clubRequestMessage.
  ///
  /// In es, this message translates to:
  /// **'Mensaje para los admins (opcional)'**
  String get clubRequestMessage;

  /// No description provided for @clubRequestDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Pedir entrar en {club}'**
  String clubRequestDialogTitle(String club);

  /// No description provided for @clubRequestDialogBody.
  ///
  /// In es, this message translates to:
  /// **'Un admin del club revisará tu solicitud y te avisaremos.'**
  String get clubRequestDialogBody;

  /// No description provided for @clubSendRequest.
  ///
  /// In es, this message translates to:
  /// **'Enviar solicitud'**
  String get clubSendRequest;

  /// No description provided for @clubYouAreAdmin.
  ///
  /// In es, this message translates to:
  /// **'Eres admin'**
  String get clubYouAreAdmin;

  /// No description provided for @clubAdmins.
  ///
  /// In es, this message translates to:
  /// **'Admins'**
  String get clubAdmins;

  /// No description provided for @clubRequests.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes'**
  String get clubRequests;

  /// No description provided for @clubRequestsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Solicitudes} =1{1 solicitud} other{{count} solicitudes}}'**
  String clubRequestsCount(int count);

  /// No description provided for @clubRequestsEmpty.
  ///
  /// In es, this message translates to:
  /// **'No hay solicitudes pendientes.'**
  String get clubRequestsEmpty;

  /// No description provided for @clubAccept.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get clubAccept;

  /// No description provided for @clubReject.
  ///
  /// In es, this message translates to:
  /// **'Rechazar'**
  String get clubReject;

  /// No description provided for @clubMembersTitle.
  ///
  /// In es, this message translates to:
  /// **'Miembros'**
  String get clubMembersTitle;

  /// No description provided for @clubMakeAdmin.
  ///
  /// In es, this message translates to:
  /// **'Hacer admin'**
  String get clubMakeAdmin;

  /// No description provided for @clubRemoveAdmin.
  ///
  /// In es, this message translates to:
  /// **'Quitar admin'**
  String get clubRemoveAdmin;

  /// No description provided for @clubEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar club'**
  String get clubEdit;

  /// No description provided for @clubOpenBadge.
  ///
  /// In es, this message translates to:
  /// **'Abierto'**
  String get clubOpenBadge;

  /// No description provided for @clubApprovalBadge.
  ///
  /// In es, this message translates to:
  /// **'Con aprobación'**
  String get clubApprovalBadge;

  /// No description provided for @eventRegister.
  ///
  /// In es, this message translates to:
  /// **'Inscribirme'**
  String get eventRegister;

  /// No description provided for @eventRegistered.
  ///
  /// In es, this message translates to:
  /// **'Inscrito'**
  String get eventRegistered;

  /// No description provided for @eventWaitlist.
  ///
  /// In es, this message translates to:
  /// **'En lista de espera'**
  String get eventWaitlist;

  /// No description provided for @eventCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar inscripción'**
  String get eventCancel;

  /// No description provided for @eventSeats.
  ///
  /// In es, this message translates to:
  /// **'{taken} / {total} plazas'**
  String eventSeats(int taken, int total);

  /// No description provided for @eventOnline.
  ///
  /// In es, this message translates to:
  /// **'Online'**
  String get eventOnline;

  /// No description provided for @messagesTitle.
  ///
  /// In es, this message translates to:
  /// **'Mensajes'**
  String get messagesTitle;

  /// No description provided for @messagesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'{conversations} conversaciones · {unread} mensajes sin leer'**
  String messagesSubtitle(int conversations, int unread);

  /// No description provided for @conversationsTitle.
  ///
  /// In es, this message translates to:
  /// **'Conversaciones'**
  String get conversationsTitle;

  /// No description provided for @noConversations.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes conversaciones. Escribe a un alumni desde su perfil o desde una publicación.'**
  String get noConversations;

  /// No description provided for @messageHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe un mensaje…'**
  String get messageHint;

  /// No description provided for @messageSend.
  ///
  /// In es, this message translates to:
  /// **'Enviar mensaje'**
  String get messageSend;

  /// No description provided for @messageCategory.
  ///
  /// In es, this message translates to:
  /// **'Categoría'**
  String get messageCategory;

  /// No description provided for @newConversation.
  ///
  /// In es, this message translates to:
  /// **'Nueva conversación con {name}'**
  String newConversation(String name);

  /// No description provided for @messageSending.
  ///
  /// In es, this message translates to:
  /// **'Enviando…'**
  String get messageSending;

  /// No description provided for @messageSent.
  ///
  /// In es, this message translates to:
  /// **'Enviado'**
  String get messageSent;

  /// No description provided for @messageRead.
  ///
  /// In es, this message translates to:
  /// **'Leído'**
  String get messageRead;

  /// No description provided for @messageFailed.
  ///
  /// In es, this message translates to:
  /// **'No enviado. Toca para reintentar.'**
  String get messageFailed;

  /// No description provided for @back.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get back;

  /// No description provided for @catSolicitudInformacion.
  ///
  /// In es, this message translates to:
  /// **'Solicitud de información'**
  String get catSolicitudInformacion;

  /// No description provided for @catOportunidadLaboral.
  ///
  /// In es, this message translates to:
  /// **'Oportunidad laboral'**
  String get catOportunidadLaboral;

  /// No description provided for @catMentoria.
  ///
  /// In es, this message translates to:
  /// **'Mentoría'**
  String get catMentoria;

  /// No description provided for @catNetworking.
  ///
  /// In es, this message translates to:
  /// **'Networking'**
  String get catNetworking;

  /// No description provided for @catEvento.
  ///
  /// In es, this message translates to:
  /// **'Evento'**
  String get catEvento;

  /// No description provided for @catColaboracionEmpresarial.
  ///
  /// In es, this message translates to:
  /// **'Colaboración empresarial'**
  String get catColaboracionEmpresarial;

  /// No description provided for @orientadorTitle.
  ///
  /// In es, this message translates to:
  /// **'Orientador'**
  String get orientadorTitle;

  /// No description provided for @orientadorPhase.
  ///
  /// In es, this message translates to:
  /// **'Fase'**
  String get orientadorPhase;

  /// No description provided for @orientadorCountry.
  ///
  /// In es, this message translates to:
  /// **'País de interés'**
  String get orientadorCountry;

  /// No description provided for @orientadorSector.
  ///
  /// In es, this message translates to:
  /// **'Sector'**
  String get orientadorSector;

  /// No description provided for @orientadorHint.
  ///
  /// In es, this message translates to:
  /// **'Ej.: Termino la beca en Berlín y quiero preparar las entrevistas de Fase II…'**
  String get orientadorHint;

  /// No description provided for @orientadorSubmit.
  ///
  /// In es, this message translates to:
  /// **'Pedir orientación'**
  String get orientadorSubmit;

  /// No description provided for @orientadorLoading.
  ///
  /// In es, this message translates to:
  /// **'Buscando…'**
  String get orientadorLoading;

  /// No description provided for @orientadorSteps.
  ///
  /// In es, this message translates to:
  /// **'Pasos recomendados'**
  String get orientadorSteps;

  /// No description provided for @orientadorAlumni.
  ///
  /// In es, this message translates to:
  /// **'Alumni con quien hablar'**
  String get orientadorAlumni;

  /// No description provided for @orientadorRemaining.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Te queda 1 consulta hoy} other{Te quedan {count} consultas hoy}}'**
  String orientadorRemaining(int count);

  /// No description provided for @orientadorRateLimited.
  ///
  /// In es, this message translates to:
  /// **'Has alcanzado el límite de consultas de hoy. Vuelve mañana.'**
  String get orientadorRateLimited;

  /// No description provided for @profileTrajectory.
  ///
  /// In es, this message translates to:
  /// **'Trayectoria'**
  String get profileTrajectory;

  /// No description provided for @profileAbout.
  ///
  /// In es, this message translates to:
  /// **'Sobre mí'**
  String get profileAbout;

  /// No description provided for @profileEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar perfil'**
  String get profileEdit;

  /// No description provided for @profileSendMessage.
  ///
  /// In es, this message translates to:
  /// **'Enviar mensaje'**
  String get profileSendMessage;

  /// No description provided for @profilePosts.
  ///
  /// In es, this message translates to:
  /// **'Publicaciones'**
  String get profilePosts;

  /// No description provided for @profileCurrent.
  ///
  /// In es, this message translates to:
  /// **'Actualidad'**
  String get profileCurrent;

  /// No description provided for @profileBlock.
  ///
  /// In es, this message translates to:
  /// **'Bloquear'**
  String get profileBlock;

  /// No description provided for @profileUnblock.
  ///
  /// In es, this message translates to:
  /// **'Desbloquear'**
  String get profileUnblock;

  /// No description provided for @profileBlockConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Bloquear a {name}? No podrá ver tu contenido ni escribirte, y dejaréis de seguiros.'**
  String profileBlockConfirm(String name);

  /// No description provided for @profileNotAvailable.
  ///
  /// In es, this message translates to:
  /// **'Este perfil no está disponible.'**
  String get profileNotAvailable;

  /// No description provided for @fieldName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get fieldName;

  /// No description provided for @fieldRole.
  ///
  /// In es, this message translates to:
  /// **'Cargo'**
  String get fieldRole;

  /// No description provided for @fieldCompany.
  ///
  /// In es, this message translates to:
  /// **'Empresa'**
  String get fieldCompany;

  /// No description provided for @fieldPhase.
  ///
  /// In es, this message translates to:
  /// **'Fase'**
  String get fieldPhase;

  /// No description provided for @fieldCountry.
  ///
  /// In es, this message translates to:
  /// **'País'**
  String get fieldCountry;

  /// No description provided for @fieldCity.
  ///
  /// In es, this message translates to:
  /// **'Ciudad'**
  String get fieldCity;

  /// No description provided for @fieldSector.
  ///
  /// In es, this message translates to:
  /// **'Sector'**
  String get fieldSector;

  /// No description provided for @fieldBio.
  ///
  /// In es, this message translates to:
  /// **'Sobre mí'**
  String get fieldBio;

  /// No description provided for @fieldFrom.
  ///
  /// In es, this message translates to:
  /// **'Desde'**
  String get fieldFrom;

  /// No description provided for @fieldTo.
  ///
  /// In es, this message translates to:
  /// **'Hasta'**
  String get fieldTo;

  /// No description provided for @addExperience.
  ///
  /// In es, this message translates to:
  /// **'Añadir experiencia'**
  String get addExperience;

  /// No description provided for @editExperience.
  ///
  /// In es, this message translates to:
  /// **'Editar experiencia'**
  String get editExperience;

  /// No description provided for @deleteExperience.
  ///
  /// In es, this message translates to:
  /// **'Eliminar experiencia'**
  String get deleteExperience;

  /// No description provided for @experienceCurrent.
  ///
  /// In es, this message translates to:
  /// **'Trabajo aquí actualmente'**
  String get experienceCurrent;

  /// No description provided for @experienceEmpty.
  ///
  /// In es, this message translates to:
  /// **'Añade tus puestos para que otros socios conozcan tu trayectoria.'**
  String get experienceEmpty;

  /// No description provided for @choose.
  ///
  /// In es, this message translates to:
  /// **'Elegir'**
  String get choose;

  /// No description provided for @durationMonths.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 mes} other{{count} meses}}'**
  String durationMonths(int count);

  /// No description provided for @durationYears.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 año} other{{count} años}}'**
  String durationYears(int count);

  /// No description provided for @durationYearsMonths.
  ///
  /// In es, this message translates to:
  /// **'{years, plural, =1{1 año} other{{years} años}} y {months, plural, =1{1 mes} other{{months} meses}}'**
  String durationYearsMonths(int years, int months);

  /// No description provided for @changePhoto.
  ///
  /// In es, this message translates to:
  /// **'Cambiar foto'**
  String get changePhoto;

  /// No description provided for @cropPhotoTitle.
  ///
  /// In es, this message translates to:
  /// **'Ajusta tu foto'**
  String get cropPhotoTitle;

  /// No description provided for @cropPhotoHint.
  ///
  /// In es, this message translates to:
  /// **'Arrastra para encuadrar y pellizca para acercar.'**
  String get cropPhotoHint;

  /// No description provided for @cropZoom.
  ///
  /// In es, this message translates to:
  /// **'Zoom'**
  String get cropZoom;

  /// No description provided for @cropStraighten.
  ///
  /// In es, this message translates to:
  /// **'Enderezar'**
  String get cropStraighten;

  /// No description provided for @cropRotate.
  ///
  /// In es, this message translates to:
  /// **'Girar 90°'**
  String get cropRotate;

  /// No description provided for @cropReset.
  ///
  /// In es, this message translates to:
  /// **'Restablecer'**
  String get cropReset;

  /// No description provided for @usePhoto.
  ///
  /// In es, this message translates to:
  /// **'Usar foto'**
  String get usePhoto;

  /// No description provided for @photoFromGallery.
  ///
  /// In es, this message translates to:
  /// **'Elegir de la galería'**
  String get photoFromGallery;

  /// No description provided for @photoFromCamera.
  ///
  /// In es, this message translates to:
  /// **'Hacer una foto'**
  String get photoFromCamera;

  /// No description provided for @imageUnreadable.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer la imagen. Prueba con otra (JPEG, PNG o WebP).'**
  String get imageUnreadable;

  /// No description provided for @save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In es, this message translates to:
  /// **'Cambios guardados'**
  String get saved;

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In es, this message translates to:
  /// **'Confirmar'**
  String get confirm;

  /// No description provided for @delete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get delete;

  /// No description provided for @requiredField.
  ///
  /// In es, this message translates to:
  /// **'Campo obligatorio'**
  String get requiredField;

  /// No description provided for @notificationsTitle.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In es, this message translates to:
  /// **'No tienes notificaciones.'**
  String get notificationsEmpty;

  /// No description provided for @markAllRead.
  ///
  /// In es, this message translates to:
  /// **'Marcar todo como leído'**
  String get markAllRead;

  /// No description provided for @notifFollow.
  ///
  /// In es, this message translates to:
  /// **'{name} empezó a seguirte'**
  String notifFollow(String name);

  /// No description provided for @notifFollowMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más empezaron a seguirte'**
  String notifFollowMany(String name, int others);

  /// No description provided for @notifRecommendation.
  ///
  /// In es, this message translates to:
  /// **'{name} recomendó tu publicación'**
  String notifRecommendation(String name);

  /// No description provided for @notifRecommendationMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más recomendaron tu publicación'**
  String notifRecommendationMany(String name, int others);

  /// No description provided for @notifComment.
  ///
  /// In es, this message translates to:
  /// **'{name} comentó tu publicación'**
  String notifComment(String name);

  /// No description provided for @notifCommentMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más comentaron tu publicación'**
  String notifCommentMany(String name, int others);

  /// No description provided for @notifNews.
  ///
  /// In es, this message translates to:
  /// **'Novedad: {title}'**
  String notifNews(String title);

  /// No description provided for @notifGeneric.
  ///
  /// In es, this message translates to:
  /// **'Tienes novedades'**
  String get notifGeneric;

  /// No description provided for @settingsTitle.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settingsTitle;

  /// No description provided for @settingsNotifications.
  ///
  /// In es, this message translates to:
  /// **'Preferencias de notificación'**
  String get settingsNotifications;

  /// No description provided for @settingsPrivacy.
  ///
  /// In es, this message translates to:
  /// **'Privacidad'**
  String get settingsPrivacy;

  /// No description provided for @settingsExport.
  ///
  /// In es, this message translates to:
  /// **'Exportar mis datos'**
  String get settingsExport;

  /// No description provided for @settingsExportDone.
  ///
  /// In es, this message translates to:
  /// **'Tus datos están listos para compartir o guardar.'**
  String get settingsExportDone;

  /// No description provided for @settingsDelete.
  ///
  /// In es, this message translates to:
  /// **'Borrar mi cuenta'**
  String get settingsDelete;

  /// No description provided for @settingsDeleteBody.
  ///
  /// In es, this message translates to:
  /// **'Se borrarán tu perfil, publicaciones, comentarios, mensajes enviados, imágenes y preferencias. No se puede deshacer. Escribe BORRAR MI CUENTA para confirmar.'**
  String get settingsDeleteBody;

  /// No description provided for @settingsDeleteConfirmWord.
  ///
  /// In es, this message translates to:
  /// **'BORRAR MI CUENTA'**
  String get settingsDeleteConfirmWord;

  /// No description provided for @settingsSignOut.
  ///
  /// In es, this message translates to:
  /// **'Cerrar sesión'**
  String get settingsSignOut;

  /// No description provided for @settingsBlocked.
  ///
  /// In es, this message translates to:
  /// **'Personas bloqueadas'**
  String get settingsBlocked;

  /// No description provided for @settingsVersion.
  ///
  /// In es, this message translates to:
  /// **'Versión {version}'**
  String settingsVersion(String version);

  /// No description provided for @prefPushMessages.
  ///
  /// In es, this message translates to:
  /// **'Mensajes'**
  String get prefPushMessages;

  /// No description provided for @prefPushSocial.
  ///
  /// In es, this message translates to:
  /// **'Seguidores, recomendaciones y comentarios'**
  String get prefPushSocial;

  /// No description provided for @prefPushEvents.
  ///
  /// In es, this message translates to:
  /// **'Eventos de mis clubs'**
  String get prefPushEvents;

  /// No description provided for @prefPushNews.
  ///
  /// In es, this message translates to:
  /// **'Novedades de la asociación'**
  String get prefPushNews;

  /// No description provided for @prefEmailConsent.
  ///
  /// In es, this message translates to:
  /// **'Acepto recibir comunicaciones por email de ICEX Alumni'**
  String get prefEmailConsent;

  /// No description provided for @prefEmailNews.
  ///
  /// In es, this message translates to:
  /// **'Novedades por email'**
  String get prefEmailNews;

  /// No description provided for @prefEmailDigest.
  ///
  /// In es, this message translates to:
  /// **'Resumen semanal por email'**
  String get prefEmailDigest;

  /// No description provided for @prefPushSection.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones push'**
  String get prefPushSection;

  /// No description provided for @prefEmailSection.
  ///
  /// In es, this message translates to:
  /// **'Email'**
  String get prefEmailSection;

  /// No description provided for @privacyIntro.
  ///
  /// In es, this message translates to:
  /// **'Elige quién ve cada dato de tu perfil.'**
  String get privacyIntro;

  /// No description provided for @privacyEveryone.
  ///
  /// In es, this message translates to:
  /// **'Todos los socios'**
  String get privacyEveryone;

  /// No description provided for @privacyFollowers.
  ///
  /// In es, this message translates to:
  /// **'Solo mis seguidores'**
  String get privacyFollowers;

  /// No description provided for @privacyOnlyMe.
  ///
  /// In es, this message translates to:
  /// **'Solo yo'**
  String get privacyOnlyMe;

  /// No description provided for @privacyLocation.
  ///
  /// In es, this message translates to:
  /// **'Ubicación en el mapa'**
  String get privacyLocation;

  /// No description provided for @privacySuggestions.
  ///
  /// In es, this message translates to:
  /// **'Aparecer en sugerencias y en el Orientador'**
  String get privacySuggestions;

  /// No description provided for @errorGeneric.
  ///
  /// In es, this message translates to:
  /// **'Algo ha fallado. Inténtalo de nuevo.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión. Mostramos lo último guardado.'**
  String get errorNetwork;

  /// No description provided for @errorForbidden.
  ///
  /// In es, this message translates to:
  /// **'No tienes permiso para hacer esto.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In es, this message translates to:
  /// **'No encontrado.'**
  String get errorNotFound;

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In es, this message translates to:
  /// **'Cargando…'**
  String get loading;

  /// No description provided for @emptyFeed.
  ///
  /// In es, this message translates to:
  /// **'Sigue a otros alumni para ver aquí sus publicaciones.'**
  String get emptyFeed;

  /// No description provided for @coldStartTitle.
  ///
  /// In es, this message translates to:
  /// **'Te damos la bienvenida a la red'**
  String get coldStartTitle;

  /// No description provided for @coldStartBody.
  ///
  /// In es, this message translates to:
  /// **'Sigue a personas que conozcas o que te interesen: sus publicaciones aparecerán aquí. Mientras, esto es lo que se mueve en la comunidad.'**
  String get coldStartBody;

  /// No description provided for @highlightsTitle.
  ///
  /// In es, this message translates to:
  /// **'Destacado en la comunidad'**
  String get highlightsTitle;

  /// No description provided for @highlightsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'De alumni a los que aún no sigues'**
  String get highlightsSubtitle;

  /// No description provided for @highlightsHide.
  ///
  /// In es, this message translates to:
  /// **'Ocultar destacados'**
  String get highlightsHide;

  /// No description provided for @highlightsHidden.
  ///
  /// In es, this message translates to:
  /// **'No volverás a ver los destacados. Puedes recuperarlos en Ajustes.'**
  String get highlightsHidden;

  /// No description provided for @settingsShowHighlights.
  ///
  /// In es, this message translates to:
  /// **'Destacado en la comunidad'**
  String get settingsShowHighlights;

  /// No description provided for @settingsShowHighlightsHint.
  ///
  /// In es, this message translates to:
  /// **'Publicaciones de alumni a los que aún no sigues, cuando tu feed tiene poco'**
  String get settingsShowHighlightsHint;

  /// No description provided for @completionTitle.
  ///
  /// In es, this message translates to:
  /// **'Tu perfil está al {percent} %'**
  String completionTitle(int percent);

  /// No description provided for @completionWhy.
  ///
  /// In es, this message translates to:
  /// **'Con un perfil completo te encuentran antes y las sugerencias aciertan más.'**
  String get completionWhy;

  /// No description provided for @completionPhoto.
  ///
  /// In es, this message translates to:
  /// **'Foto'**
  String get completionPhoto;

  /// No description provided for @completionPosition.
  ///
  /// In es, this message translates to:
  /// **'Puesto y empresa'**
  String get completionPosition;

  /// No description provided for @completionLocation.
  ///
  /// In es, this message translates to:
  /// **'Ciudad'**
  String get completionLocation;

  /// No description provided for @completionSector.
  ///
  /// In es, this message translates to:
  /// **'Sector'**
  String get completionSector;

  /// No description provided for @completionBio.
  ///
  /// In es, this message translates to:
  /// **'Sobre ti'**
  String get completionBio;

  /// No description provided for @completionExperience.
  ///
  /// In es, this message translates to:
  /// **'Trayectoria'**
  String get completionExperience;

  /// No description provided for @timeNow.
  ///
  /// In es, this message translates to:
  /// **'ahora'**
  String get timeNow;

  /// No description provided for @timeMinutes.
  ///
  /// In es, this message translates to:
  /// **'hace {n} min'**
  String timeMinutes(int n);

  /// No description provided for @timeHours.
  ///
  /// In es, this message translates to:
  /// **'hace {n} h'**
  String timeHours(int n);

  /// No description provided for @timeYesterday.
  ///
  /// In es, this message translates to:
  /// **'ayer'**
  String get timeYesterday;

  /// No description provided for @timeDays.
  ///
  /// In es, this message translates to:
  /// **'hace {n} días'**
  String timeDays(int n);

  /// No description provided for @reportTitle.
  ///
  /// In es, this message translates to:
  /// **'Denunciar contenido'**
  String get reportTitle;

  /// No description provided for @reportSpam.
  ///
  /// In es, this message translates to:
  /// **'Spam'**
  String get reportSpam;

  /// No description provided for @reportHarassment.
  ///
  /// In es, this message translates to:
  /// **'Acoso'**
  String get reportHarassment;

  /// No description provided for @reportInappropriate.
  ///
  /// In es, this message translates to:
  /// **'Contenido inapropiado'**
  String get reportInappropriate;

  /// No description provided for @reportPersonalData.
  ///
  /// In es, this message translates to:
  /// **'Datos personales'**
  String get reportPersonalData;

  /// No description provided for @reportImpersonation.
  ///
  /// In es, this message translates to:
  /// **'Suplantación'**
  String get reportImpersonation;

  /// No description provided for @reportOther.
  ///
  /// In es, this message translates to:
  /// **'Otro motivo'**
  String get reportOther;

  /// No description provided for @reportThanks.
  ///
  /// In es, this message translates to:
  /// **'Gracias. El equipo de moderación lo revisará.'**
  String get reportThanks;

  /// No description provided for @close.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get close;

  /// No description provided for @moreOptions.
  ///
  /// In es, this message translates to:
  /// **'Más opciones'**
  String get moreOptions;

  /// No description provided for @copyText.
  ///
  /// In es, this message translates to:
  /// **'Copiar texto'**
  String get copyText;

  /// No description provided for @copied.
  ///
  /// In es, this message translates to:
  /// **'Copiado'**
  String get copied;

  /// No description provided for @chatMute.
  ///
  /// In es, this message translates to:
  /// **'Silenciar avisos'**
  String get chatMute;

  /// No description provided for @chatUnmute.
  ///
  /// In es, this message translates to:
  /// **'Activar avisos'**
  String get chatUnmute;

  /// No description provided for @chatMuted.
  ///
  /// In es, this message translates to:
  /// **'Conversación silenciada. No recibirás avisos de sus mensajes.'**
  String get chatMuted;

  /// No description provided for @chatUnmuted.
  ///
  /// In es, this message translates to:
  /// **'Avisos activados'**
  String get chatUnmuted;

  /// No description provided for @chatViewProfile.
  ///
  /// In es, this message translates to:
  /// **'Ver perfil'**
  String get chatViewProfile;

  /// No description provided for @commentDelete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar comentario'**
  String get commentDelete;

  /// No description provided for @commentDeleted.
  ///
  /// In es, this message translates to:
  /// **'Comentario eliminado'**
  String get commentDeleted;

  /// No description provided for @viewProfileOf.
  ///
  /// In es, this message translates to:
  /// **'Ver el perfil de {name}'**
  String viewProfileOf(String name);

  /// No description provided for @deletePostBody.
  ///
  /// In es, this message translates to:
  /// **'La publicación desaparecerá de tu perfil y del feed. No se puede deshacer.'**
  String get deletePostBody;

  /// No description provided for @shareInNetworkHint.
  ///
  /// In es, this message translates to:
  /// **'Añade tu opinión (opcional)'**
  String get shareInNetworkHint;

  /// No description provided for @sharedDone.
  ///
  /// In es, this message translates to:
  /// **'Compartido en tu red'**
  String get sharedDone;

  /// No description provided for @shareDefaultText.
  ///
  /// In es, this message translates to:
  /// **'Comparto esta publicación'**
  String get shareDefaultText;

  /// No description provided for @composeTitle.
  ///
  /// In es, this message translates to:
  /// **'Crear publicación'**
  String get composeTitle;

  /// No description provided for @composeHint.
  ///
  /// In es, this message translates to:
  /// **'¿Qué quieres compartir con la comunidad ICEX Alumni?'**
  String get composeHint;

  /// No description provided for @composeEventHint.
  ///
  /// In es, this message translates to:
  /// **'Describe el plan: qué haréis, horario, qué llevar, cómo llegar…'**
  String get composeEventHint;

  /// No description provided for @composeOfferHint.
  ///
  /// In es, this message translates to:
  /// **'Describe la oferta: puesto, requisitos, condiciones y cómo aplicar…'**
  String get composeOfferHint;

  /// No description provided for @composeNewsHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe la novedad de la asociación. La verá todo el mundo en su Inicio y en Novedades.'**
  String get composeNewsHint;

  /// No description provided for @composeEventTitle.
  ///
  /// In es, this message translates to:
  /// **'Título del evento'**
  String get composeEventTitle;

  /// No description provided for @composeOfferTitle.
  ///
  /// In es, this message translates to:
  /// **'Puesto u oferta'**
  String get composeOfferTitle;

  /// No description provided for @composeNewsTitle.
  ///
  /// In es, this message translates to:
  /// **'Título de la novedad'**
  String get composeNewsTitle;

  /// No description provided for @composeEventDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha y hora'**
  String get composeEventDate;

  /// No description provided for @composeEventPlace.
  ///
  /// In es, this message translates to:
  /// **'Lugar (o «Online»)'**
  String get composeEventPlace;

  /// No description provided for @composeOfferPlace.
  ///
  /// In es, this message translates to:
  /// **'Ciudad o remoto'**
  String get composeOfferPlace;

  /// No description provided for @composeAllowSignup.
  ///
  /// In es, this message translates to:
  /// **'Permitir apuntarse'**
  String get composeAllowSignup;

  /// No description provided for @composeAllowSignupEvent.
  ///
  /// In es, this message translates to:
  /// **'Los socios pulsan «Me apunto» y tú ves la lista.'**
  String get composeAllowSignupEvent;

  /// No description provided for @composeAllowSignupOffer.
  ///
  /// In es, this message translates to:
  /// **'Los socios muestran interés y tú ves quiénes son.'**
  String get composeAllowSignupOffer;

  /// No description provided for @composeSeats.
  ///
  /// In es, this message translates to:
  /// **'Plazas (opcional)'**
  String get composeSeats;

  /// No description provided for @composeSeatsHelp.
  ///
  /// In es, this message translates to:
  /// **'Déjalo vacío si no hay límite.'**
  String get composeSeatsHelp;

  /// No description provided for @activitySignup.
  ///
  /// In es, this message translates to:
  /// **'Me apunto'**
  String get activitySignup;

  /// No description provided for @activityInterest.
  ///
  /// In es, this message translates to:
  /// **'Me interesa'**
  String get activityInterest;

  /// No description provided for @activityGoing.
  ///
  /// In es, this message translates to:
  /// **'Te has apuntado'**
  String get activityGoing;

  /// No description provided for @activityInterested.
  ///
  /// In es, this message translates to:
  /// **'Has mostrado interés'**
  String get activityInterested;

  /// No description provided for @activityNotGoing.
  ///
  /// In es, this message translates to:
  /// **'Ya no voy'**
  String get activityNotGoing;

  /// No description provided for @activityNotInterested.
  ///
  /// In es, this message translates to:
  /// **'Retirar'**
  String get activityNotInterested;

  /// No description provided for @activityFull.
  ///
  /// In es, this message translates to:
  /// **'Completo'**
  String get activityFull;

  /// No description provided for @activityStarted.
  ///
  /// In es, this message translates to:
  /// **'Ya ha empezado'**
  String get activityStarted;

  /// No description provided for @activitySignedUp.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Nadie apuntado todavía} =1{1 persona apuntada} other{{count} personas apuntadas}}'**
  String activitySignedUp(int count);

  /// No description provided for @activitySeatsLeft.
  ///
  /// In es, this message translates to:
  /// **'{left, plural, =0{Sin plazas libres} =1{Queda 1 plaza} other{Quedan {left} plazas}} de {total}'**
  String activitySeatsLeft(int left, int total);

  /// No description provided for @activitySeeSignups.
  ///
  /// In es, this message translates to:
  /// **'Ver inscritos ({count})'**
  String activitySeeSignups(int count);

  /// No description provided for @activitySignupsTitle.
  ///
  /// In es, this message translates to:
  /// **'Inscritos'**
  String get activitySignupsTitle;

  /// No description provided for @activitySignupsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Todavía no se ha apuntado nadie.'**
  String get activitySignupsEmpty;

  /// No description provided for @afterPhotosTitle.
  ///
  /// In es, this message translates to:
  /// **'Fotos del después'**
  String get afterPhotosTitle;

  /// No description provided for @uploading.
  ///
  /// In es, this message translates to:
  /// **'Subiendo fotos…'**
  String get uploading;

  /// No description provided for @afterPhotosAdd.
  ///
  /// In es, this message translates to:
  /// **'Añadir fotos del después'**
  String get afterPhotosAdd;

  /// No description provided for @afterPhotosCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 foto del después} other{{count} fotos del después}}'**
  String afterPhotosCount(int count);

  /// No description provided for @composeDiscardTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar la publicación?'**
  String get composeDiscardTitle;

  /// No description provided for @composeDiscardBody.
  ///
  /// In es, this message translates to:
  /// **'Perderás lo que has escrito.'**
  String get composeDiscardBody;

  /// No description provided for @keepEditing.
  ///
  /// In es, this message translates to:
  /// **'Seguir editando'**
  String get keepEditing;

  /// No description provided for @discard.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get discard;

  /// No description provided for @removePhoto.
  ///
  /// In es, this message translates to:
  /// **'Quitar foto'**
  String get removePhoto;

  /// No description provided for @composerEvent.
  ///
  /// In es, this message translates to:
  /// **'Evento'**
  String get composerEvent;

  /// No description provided for @composerPublished.
  ///
  /// In es, this message translates to:
  /// **'Publicado'**
  String get composerPublished;

  /// No description provided for @exploreNetwork.
  ///
  /// In es, this message translates to:
  /// **'Explorar la red'**
  String get exploreNetwork;

  /// No description provided for @seeAll.
  ///
  /// In es, this message translates to:
  /// **'Ver todo'**
  String get seeAll;

  /// No description provided for @dismiss.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get dismiss;

  /// No description provided for @postTitle.
  ///
  /// In es, this message translates to:
  /// **'Publicación'**
  String get postTitle;

  /// No description provided for @profileNoPosts.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay publicaciones.'**
  String get profileNoPosts;

  /// No description provided for @followsYou.
  ///
  /// In es, this message translates to:
  /// **'Te sigue'**
  String get followsYou;

  /// No description provided for @postsLabel.
  ///
  /// In es, this message translates to:
  /// **'publicaciones'**
  String get postsLabel;

  /// No description provided for @profileBlocked.
  ///
  /// In es, this message translates to:
  /// **'Has bloqueado a {name}'**
  String profileBlocked(String name);

  /// No description provided for @today.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get yesterday;

  /// No description provided for @messageFailedTapRetry.
  ///
  /// In es, this message translates to:
  /// **'No enviado · toca para reintentar'**
  String get messageFailedTapRetry;

  /// No description provided for @noConversationsFilter.
  ///
  /// In es, this message translates to:
  /// **'No hay conversaciones en esta categoría.'**
  String get noConversationsFilter;

  /// No description provided for @clearSearch.
  ///
  /// In es, this message translates to:
  /// **'Borrar búsqueda'**
  String get clearSearch;

  /// No description provided for @filters.
  ///
  /// In es, this message translates to:
  /// **'Filtros'**
  String get filters;

  /// No description provided for @directoryGroups.
  ///
  /// In es, this message translates to:
  /// **'Grupos de alumni'**
  String get directoryGroups;

  /// No description provided for @clearFilters.
  ///
  /// In es, this message translates to:
  /// **'Quitar filtros'**
  String get clearFilters;

  /// No description provided for @showResults.
  ///
  /// In es, this message translates to:
  /// **'Ver resultados'**
  String get showResults;

  /// No description provided for @notificationsNew.
  ///
  /// In es, this message translates to:
  /// **'Nuevas'**
  String get notificationsNew;

  /// No description provided for @notificationsEarlier.
  ///
  /// In es, this message translates to:
  /// **'Anteriores'**
  String get notificationsEarlier;

  /// No description provided for @change.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get change;

  /// No description provided for @unsavedChangesTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Descartar los cambios?'**
  String get unsavedChangesTitle;

  /// No description provided for @unsavedChangesBody.
  ///
  /// In es, this message translates to:
  /// **'Tienes cambios sin guardar en tu perfil.'**
  String get unsavedChangesBody;

  /// No description provided for @loginFeatureWorld.
  ///
  /// In es, this message translates to:
  /// **'Encuentra alumni en cualquier país'**
  String get loginFeatureWorld;

  /// No description provided for @loginFeaturePromo.
  ///
  /// In es, this message translates to:
  /// **'Conecta con tu promoción y tu club'**
  String get loginFeaturePromo;

  /// No description provided for @loginFeatureOpportunities.
  ///
  /// In es, this message translates to:
  /// **'Descubre ofertas, mentorías y eventos'**
  String get loginFeatureOpportunities;

  /// No description provided for @loginNotMember.
  ///
  /// In es, this message translates to:
  /// **'¿Aún no eres socio?'**
  String get loginNotMember;

  /// No description provided for @loginJoin.
  ///
  /// In es, this message translates to:
  /// **'Hazte socio'**
  String get loginJoin;

  /// No description provided for @accessDeniedOtherAccount.
  ///
  /// In es, this message translates to:
  /// **'Entrar con otra cuenta'**
  String get accessDeniedOtherAccount;

  /// No description provided for @linkOpenError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir {url}'**
  String linkOpenError(String url);

  /// No description provided for @devLoginTitle.
  ///
  /// In es, this message translates to:
  /// **'Modo desarrollo'**
  String get devLoginTitle;

  /// No description provided for @devLoginHint.
  ///
  /// In es, this message translates to:
  /// **'Entra directamente como una cuenta de prueba, sin navegador. No aparece en producción.'**
  String get devLoginHint;

  /// No description provided for @readMore.
  ///
  /// In es, this message translates to:
  /// **'Leer más'**
  String get readMore;

  /// No description provided for @showLess.
  ///
  /// In es, this message translates to:
  /// **'Mostrar menos'**
  String get showLess;

  /// No description provided for @homeGreeting.
  ///
  /// In es, this message translates to:
  /// **'Hola, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Lo último de tu red ICEX Alumni'**
  String get homeSubtitle;

  /// No description provided for @orientadorIntro.
  ///
  /// In es, this message translates to:
  /// **'Elige tu situación y te proponemos pasos concretos y alumni con quienes hablar.'**
  String get orientadorIntro;

  /// No description provided for @orientadorQuestion.
  ///
  /// In es, this message translates to:
  /// **'¿En qué te podemos orientar?'**
  String get orientadorQuestion;

  /// No description provided for @orientadorContext.
  ///
  /// In es, this message translates to:
  /// **'Tu situación'**
  String get orientadorContext;

  /// No description provided for @newsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Todavía no hay comunicados de la asociación.'**
  String get newsEmpty;

  /// No description provided for @betaBadge.
  ///
  /// In es, this message translates to:
  /// **'BETA'**
  String get betaBadge;

  /// No description provided for @betaSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Estás probando la beta de la red profesional de ICEX Alumni. Crea tu cuenta y cuéntanos qué te parece.'**
  String get betaSubtitle;

  /// No description provided for @betaCreateAccount.
  ///
  /// In es, this message translates to:
  /// **'Crear cuenta'**
  String get betaCreateAccount;

  /// No description provided for @betaHaveAccount.
  ///
  /// In es, this message translates to:
  /// **'Ya tengo cuenta'**
  String get betaHaveAccount;

  /// No description provided for @betaPrivacyNote.
  ///
  /// In es, this message translates to:
  /// **'Beta abierta: no hace falta ser socio. Más adelante podrás vincular tu cuenta de ICEX Alumni.'**
  String get betaPrivacyNote;

  /// No description provided for @guestSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Estás probando la beta de la red profesional de ICEX Alumni. No necesitas cuenta: escribe tu nombre y entra.'**
  String get guestSubtitle;

  /// No description provided for @guestNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Tu nombre (lo verán los demás probadores)'**
  String get guestNameLabel;

  /// No description provided for @guestNameTooShort.
  ///
  /// In es, this message translates to:
  /// **'Escribe al menos 2 caracteres'**
  String get guestNameTooShort;

  /// No description provided for @guestEnter.
  ///
  /// In es, this message translates to:
  /// **'Entrar a la beta'**
  String get guestEnter;

  /// No description provided for @guestNote.
  ///
  /// In es, this message translates to:
  /// **'Beta de prueba sin cuenta. Tu perfil vive solo en este móvil: si cierras sesión o desinstalas la app, no podrás recuperarlo. No publiques datos personales ni confidenciales.'**
  String get guestNote;

  /// No description provided for @authErrGuestClosed.
  ///
  /// In es, this message translates to:
  /// **'La beta de prueba no está abierta en este momento.'**
  String get authErrGuestClosed;

  /// No description provided for @guestSignOutTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Salir de la beta?'**
  String get guestSignOutTitle;

  /// No description provided for @guestSignOutBody.
  ///
  /// In es, this message translates to:
  /// **'Entraste sin cuenta, así que no podrás volver a este perfil: al entrar de nuevo se creará uno nuevo.'**
  String get guestSignOutBody;

  /// No description provided for @guestSignOutConfirm.
  ///
  /// In es, this message translates to:
  /// **'Salir'**
  String get guestSignOutConfirm;

  /// No description provided for @authEmail.
  ///
  /// In es, this message translates to:
  /// **'Correo electrónico'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get authPassword;

  /// No description provided for @authPasswordHint.
  ///
  /// In es, this message translates to:
  /// **'Mínimo 8 caracteres'**
  String get authPasswordHint;

  /// No description provided for @authName.
  ///
  /// In es, this message translates to:
  /// **'Nombre y apellidos'**
  String get authName;

  /// No description provided for @authPromo.
  ///
  /// In es, this message translates to:
  /// **'Promoción ICEX (opcional, si eres alumni)'**
  String get authPromo;

  /// No description provided for @authPromoNone.
  ///
  /// In es, this message translates to:
  /// **'Sin promoción'**
  String get authPromoNone;

  /// No description provided for @authShowPassword.
  ///
  /// In es, this message translates to:
  /// **'Mostrar contraseña'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In es, this message translates to:
  /// **'Ocultar contraseña'**
  String get authHidePassword;

  /// No description provided for @authAcceptPrivacy.
  ///
  /// In es, this message translates to:
  /// **'He leído y acepto la política de privacidad'**
  String get authAcceptPrivacy;

  /// No description provided for @authReadPrivacy.
  ///
  /// In es, this message translates to:
  /// **'Leer la política de privacidad'**
  String get authReadPrivacy;

  /// No description provided for @authSignInTitle.
  ///
  /// In es, this message translates to:
  /// **'Entrar'**
  String get authSignInTitle;

  /// No description provided for @authSignInButton.
  ///
  /// In es, this message translates to:
  /// **'Entrar'**
  String get authSignInButton;

  /// No description provided for @authSignUpTitle.
  ///
  /// In es, this message translates to:
  /// **'Crear cuenta'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpButton.
  ///
  /// In es, this message translates to:
  /// **'Crear mi cuenta'**
  String get authSignUpButton;

  /// No description provided for @authForgot.
  ///
  /// In es, this message translates to:
  /// **'¿Has olvidado tu contraseña?'**
  String get authForgot;

  /// No description provided for @authNoAccount.
  ///
  /// In es, this message translates to:
  /// **'¿No tienes cuenta? Crear una'**
  String get authNoAccount;

  /// No description provided for @authHaveAccount.
  ///
  /// In es, this message translates to:
  /// **'¿Ya tienes cuenta? Entrar'**
  String get authHaveAccount;

  /// No description provided for @authInvalidEmail.
  ///
  /// In es, this message translates to:
  /// **'Escribe un correo válido'**
  String get authInvalidEmail;

  /// No description provided for @authShortPassword.
  ///
  /// In es, this message translates to:
  /// **'La contraseña debe tener al menos 8 caracteres'**
  String get authShortPassword;

  /// No description provided for @authNameRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu nombre (mínimo 2 letras)'**
  String get authNameRequired;

  /// No description provided for @authMustAcceptPrivacy.
  ///
  /// In es, this message translates to:
  /// **'Tienes que aceptar la política de privacidad'**
  String get authMustAcceptPrivacy;

  /// No description provided for @authErrInvalidCredentials.
  ///
  /// In es, this message translates to:
  /// **'Correo o contraseña incorrectos.'**
  String get authErrInvalidCredentials;

  /// No description provided for @authErrUserExists.
  ///
  /// In es, this message translates to:
  /// **'Ya hay una cuenta con este correo. Prueba a entrar o a recuperar la contraseña.'**
  String get authErrUserExists;

  /// No description provided for @authErrWeakPassword.
  ///
  /// In es, this message translates to:
  /// **'La contraseña es demasiado débil. Usa al menos 8 caracteres y mezcla letras y números.'**
  String get authErrWeakPassword;

  /// No description provided for @authErrRateLimit.
  ///
  /// In es, this message translates to:
  /// **'Demasiados intentos seguidos. Espera unos minutos y vuelve a probar.'**
  String get authErrRateLimit;

  /// No description provided for @authErrSignupClosed.
  ///
  /// In es, this message translates to:
  /// **'El registro está cerrado en este momento.'**
  String get authErrSignupClosed;

  /// No description provided for @authErrSamePassword.
  ///
  /// In es, this message translates to:
  /// **'La contraseña nueva tiene que ser distinta de la anterior.'**
  String get authErrSamePassword;

  /// No description provided for @authForgotTitle.
  ///
  /// In es, this message translates to:
  /// **'Recuperar contraseña'**
  String get authForgotTitle;

  /// No description provided for @authForgotIntro.
  ///
  /// In es, this message translates to:
  /// **'Te enviaremos un correo con un enlace para elegir una contraseña nueva.'**
  String get authForgotIntro;

  /// No description provided for @authForgotSend.
  ///
  /// In es, this message translates to:
  /// **'Enviar enlace'**
  String get authForgotSend;

  /// No description provided for @authForgotSent.
  ///
  /// In es, this message translates to:
  /// **'Si hay una cuenta con ese correo, te acabamos de enviar el enlace. Ábrelo desde este móvil.'**
  String get authForgotSent;

  /// No description provided for @authCheckEmailTitle.
  ///
  /// In es, this message translates to:
  /// **'Revisa tu correo'**
  String get authCheckEmailTitle;

  /// No description provided for @authCheckEmailBody.
  ///
  /// In es, this message translates to:
  /// **'Te hemos enviado un enlace a {email}. Ábrelo desde este móvil para activar tu cuenta.'**
  String authCheckEmailBody(String email);

  /// No description provided for @authCheckEmailSpam.
  ///
  /// In es, this message translates to:
  /// **'¿No llega? Mira en la carpeta de correo no deseado.'**
  String get authCheckEmailSpam;

  /// No description provided for @authResend.
  ///
  /// In es, this message translates to:
  /// **'Reenviar el correo'**
  String get authResend;

  /// No description provided for @authResent.
  ///
  /// In es, this message translates to:
  /// **'Correo reenviado.'**
  String get authResent;

  /// No description provided for @authConfirmedSignIn.
  ///
  /// In es, this message translates to:
  /// **'Ya lo he confirmado: entrar'**
  String get authConfirmedSignIn;

  /// No description provided for @authBack.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get authBack;

  /// No description provided for @authNewPasswordTitle.
  ///
  /// In es, this message translates to:
  /// **'Elige una contraseña nueva'**
  String get authNewPasswordTitle;

  /// No description provided for @authNewPasswordButton.
  ///
  /// In es, this message translates to:
  /// **'Guardar y entrar'**
  String get authNewPasswordButton;

  /// No description provided for @authRepeatPassword.
  ///
  /// In es, this message translates to:
  /// **'Repite la contraseña'**
  String get authRepeatPassword;

  /// No description provided for @authPasswordsDontMatch.
  ///
  /// In es, this message translates to:
  /// **'Las contraseñas no coinciden'**
  String get authPasswordsDontMatch;

  /// No description provided for @settingsFeedback.
  ///
  /// In es, this message translates to:
  /// **'Enviar comentarios de la beta'**
  String get settingsFeedback;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In es, this message translates to:
  /// **'Política de privacidad'**
  String get settingsPrivacyPolicy;

  /// No description provided for @editPromo.
  ///
  /// In es, this message translates to:
  /// **'Promoción ICEX'**
  String get editPromo;

  /// No description provided for @editPromoHelp.
  ///
  /// In es, this message translates to:
  /// **'Si eres alumni, indica tu promoción. Aparecerá en tu perfil.'**
  String get editPromoHelp;

  /// No description provided for @navGames.
  ///
  /// In es, this message translates to:
  /// **'Pasatiempos'**
  String get navGames;

  /// No description provided for @gamesTitle.
  ///
  /// In es, this message translates to:
  /// **'Pasatiempos'**
  String get gamesTitle;

  /// No description provided for @gamesSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Un rato de ingenio al día con tu red'**
  String get gamesSubtitle;

  /// No description provided for @gamesProgress.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} hechos'**
  String gamesProgress(int done, int total);

  /// No description provided for @gamesStreak.
  ///
  /// In es, this message translates to:
  /// **'{days, plural, =1{1 día seguido} other{{days} días seguidos}}'**
  String gamesStreak(int days);

  /// No description provided for @gamesStreakNone.
  ///
  /// In es, this message translates to:
  /// **'Empieza hoy tu racha'**
  String get gamesStreakNone;

  /// No description provided for @gamesBestStreak.
  ///
  /// In es, this message translates to:
  /// **'Mejor racha: {days}'**
  String gamesBestStreak(int days);

  /// No description provided for @gamesPlay.
  ///
  /// In es, this message translates to:
  /// **'Jugar'**
  String get gamesPlay;

  /// No description provided for @gamesContinue.
  ///
  /// In es, this message translates to:
  /// **'Continuar'**
  String get gamesContinue;

  /// No description provided for @gamesPlayAgain.
  ///
  /// In es, this message translates to:
  /// **'Otra partida'**
  String get gamesPlayAgain;

  /// No description provided for @gamesPendingSend.
  ///
  /// In es, this message translates to:
  /// **'Pendiente de enviar'**
  String get gamesPendingSend;

  /// No description provided for @gamesThemeBadge.
  ///
  /// In es, this message translates to:
  /// **'Internacionalización'**
  String get gamesThemeBadge;

  /// No description provided for @gamesFollowedPlayed.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 persona de tu red ha jugado} other{{count} personas de tu red han jugado}}'**
  String gamesFollowedPlayed(int count);

  /// No description provided for @gamesBeFirst.
  ///
  /// In es, this message translates to:
  /// **'Sé el primero de tu red'**
  String get gamesBeFirst;

  /// No description provided for @gamesRanking.
  ///
  /// In es, this message translates to:
  /// **'Ranking de tu red'**
  String get gamesRanking;

  /// No description provided for @gamesRankingSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Tú y las personas que sigues'**
  String get gamesRankingSubtitle;

  /// No description provided for @gamesRankingToday.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get gamesRankingToday;

  /// No description provided for @gamesRankingWeek.
  ///
  /// In es, this message translates to:
  /// **'Esta semana'**
  String get gamesRankingWeek;

  /// No description provided for @gamesRankingAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get gamesRankingAll;

  /// No description provided for @gamesRankingEmpty.
  ///
  /// In es, this message translates to:
  /// **'Cuando las personas que sigues jueguen, aparecerán aquí.'**
  String get gamesRankingEmpty;

  /// No description provided for @gamesRankingSeeAll.
  ///
  /// In es, this message translates to:
  /// **'Ver ranking'**
  String get gamesRankingSeeAll;

  /// No description provided for @gamesYou.
  ///
  /// In es, this message translates to:
  /// **'Tú'**
  String get gamesYou;

  /// No description provided for @gamesPoints.
  ///
  /// In es, this message translates to:
  /// **'{points} pts'**
  String gamesPoints(int points);

  /// No description provided for @gamesMissions.
  ///
  /// In es, this message translates to:
  /// **'Misiones de la semana'**
  String get gamesMissions;

  /// No description provided for @gamesMissionsHint.
  ///
  /// In es, this message translates to:
  /// **'Pequeños retos opcionales. Nunca te enviaremos avisos por ellas.'**
  String get gamesMissionsHint;

  /// No description provided for @gamesMissionDone.
  ///
  /// In es, this message translates to:
  /// **'Conseguida'**
  String get gamesMissionDone;

  /// No description provided for @gamesSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes de pasatiempos'**
  String get gamesSettings;

  /// No description provided for @gamesShowOnHome.
  ///
  /// In es, this message translates to:
  /// **'Mostrar en Inicio'**
  String get gamesShowOnHome;

  /// No description provided for @gamesShowMissions.
  ///
  /// In es, this message translates to:
  /// **'Mostrar misiones semanales'**
  String get gamesShowMissions;

  /// No description provided for @gamesShowInRanking.
  ///
  /// In es, this message translates to:
  /// **'Aparecer en el ranking de mi red'**
  String get gamesShowInRanking;

  /// No description provided for @gamesShowInRankingHelp.
  ///
  /// In es, this message translates to:
  /// **'Si lo desactivas, tus resultados solo los ves tú.'**
  String get gamesShowInRankingHelp;

  /// No description provided for @gamesOffline.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión: puedes jugar y enviaremos tu resultado al volver la red.'**
  String get gamesOffline;

  /// No description provided for @gamesChallengedBy.
  ///
  /// In es, this message translates to:
  /// **'{name} te reta en {game}'**
  String gamesChallengedBy(String name, String game);

  /// No description provided for @gamesHomeTitle.
  ///
  /// In es, this message translates to:
  /// **'Pasatiempos de hoy'**
  String get gamesHomeTitle;

  /// No description provided for @gamesHomeHide.
  ///
  /// In es, this message translates to:
  /// **'Ocultar de Inicio'**
  String get gamesHomeHide;

  /// No description provided for @gamesHomeHidden.
  ///
  /// In es, this message translates to:
  /// **'Oculto. Puedes volver a mostrarlo desde Pasatiempos.'**
  String get gamesHomeHidden;

  /// No description provided for @gamesHelp.
  ///
  /// In es, this message translates to:
  /// **'Cómo se juega'**
  String get gamesHelp;

  /// No description provided for @gamesHelpOk.
  ///
  /// In es, this message translates to:
  /// **'Entendido'**
  String get gamesHelpOk;

  /// No description provided for @gamesReset.
  ///
  /// In es, this message translates to:
  /// **'Empezar de nuevo'**
  String get gamesReset;

  /// No description provided for @gamesStale.
  ///
  /// In es, this message translates to:
  /// **'Este pasatiempo era de otro día. Ya tienes los de hoy.'**
  String get gamesStale;

  /// No description provided for @gamesTime.
  ///
  /// In es, this message translates to:
  /// **'Tiempo'**
  String get gamesTime;

  /// No description provided for @gamesScore.
  ///
  /// In es, this message translates to:
  /// **'Puntos'**
  String get gamesScore;

  /// No description provided for @gamesPosition.
  ///
  /// In es, this message translates to:
  /// **'En tu red'**
  String get gamesPosition;

  /// No description provided for @gamesPositionValue.
  ///
  /// In es, this message translates to:
  /// **'{pos}.º de {total}'**
  String gamesPositionValue(int pos, int total);

  /// No description provided for @gamesSolvedTitle.
  ///
  /// In es, this message translates to:
  /// **'¡Resuelto!'**
  String get gamesSolvedTitle;

  /// No description provided for @gamesFailedTitle.
  ///
  /// In es, this message translates to:
  /// **'¡Casi!'**
  String get gamesFailedTitle;

  /// No description provided for @gamesGameOver.
  ///
  /// In es, this message translates to:
  /// **'Fin de la partida'**
  String get gamesGameOver;

  /// No description provided for @gamesShareFeed.
  ///
  /// In es, this message translates to:
  /// **'Compartir en el feed'**
  String get gamesShareFeed;

  /// No description provided for @gamesShareOut.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get gamesShareOut;

  /// No description provided for @gamesChallenge.
  ///
  /// In es, this message translates to:
  /// **'Retar'**
  String get gamesChallenge;

  /// No description provided for @gamesChallengeTitle.
  ///
  /// In es, this message translates to:
  /// **'Reta a tu red'**
  String get gamesChallengeTitle;

  /// No description provided for @gamesChallengeHint.
  ///
  /// In es, this message translates to:
  /// **'Les llegará un aviso para jugar el de hoy.'**
  String get gamesChallengeHint;

  /// No description provided for @gamesChallengeSend.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Retar a 1 persona} other{Retar a {count} personas}}'**
  String gamesChallengeSend(int count);

  /// No description provided for @gamesChallengeSent.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Ya habían jugado todos} =1{Reto enviado} other{{count} retos enviados}}'**
  String gamesChallengeSent(int count);

  /// No description provided for @gamesChallengeEmpty.
  ///
  /// In es, this message translates to:
  /// **'Sigue a alguien para poder retarle.'**
  String get gamesChallengeEmpty;

  /// No description provided for @gamesSavedOffline.
  ///
  /// In es, this message translates to:
  /// **'Guardado. Lo enviaremos cuando vuelva la conexión.'**
  String get gamesSavedOffline;

  /// No description provided for @gamesComeBack.
  ///
  /// In es, this message translates to:
  /// **'Mañana habrá uno nuevo.'**
  String get gamesComeBack;

  /// No description provided for @gamesClose.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get gamesClose;

  /// No description provided for @gamesNumber.
  ///
  /// In es, this message translates to:
  /// **'n.º {n}'**
  String gamesNumber(int n);

  /// No description provided for @gameSedes.
  ///
  /// In es, this message translates to:
  /// **'Sedes'**
  String get gameSedes;

  /// No description provided for @gameSedesTagline.
  ///
  /// In es, this message translates to:
  /// **'Una oficina por región'**
  String get gameSedesTagline;

  /// No description provided for @gameSedesHelp.
  ///
  /// In es, this message translates to:
  /// **'Abre una Oficina Comercial en cada fila, en cada columna y en cada región de color.\n\nDos oficinas nunca pueden tocarse, ni siquiera en diagonal.\n\nToca una vez para marcar ✕ (descartada) y otra para colocar la oficina. Arrastra para marcar varias ✕ seguidas.'**
  String get gameSedesHelp;

  /// No description provided for @gameCrucigrama.
  ///
  /// In es, this message translates to:
  /// **'Crucigrama'**
  String get gameCrucigrama;

  /// No description provided for @gameCrucigramaTagline.
  ///
  /// In es, this message translates to:
  /// **'Comercio exterior en palabras'**
  String get gameCrucigramaTagline;

  /// No description provided for @gameCrucigramaHelp.
  ///
  /// In es, this message translates to:
  /// **'Toca una casilla y escribe. Toca otra vez la misma casilla para cambiar entre horizontal y vertical.\n\nCada palabra se pone en verde cuando es correcta. Sin tildes: la Ñ sí cuenta.'**
  String get gameCrucigramaHelp;

  /// No description provided for @gameSudoku.
  ///
  /// In es, this message translates to:
  /// **'Sudoku'**
  String get gameSudoku;

  /// No description provided for @gameSudokuTagline.
  ///
  /// In es, this message translates to:
  /// **'Lógica con números'**
  String get gameSudokuTagline;

  /// No description provided for @gameSudokuHelp.
  ///
  /// In es, this message translates to:
  /// **'Completa el tablero para que cada fila, cada columna y cada caja tengan todos los números sin repetir.\n\nActiva «Notas» para apuntar candidatos a lápiz.'**
  String get gameSudokuHelp;

  /// No description provided for @gameMercado.
  ///
  /// In es, this message translates to:
  /// **'¿Qué mercado es?'**
  String get gameMercado;

  /// No description provided for @gameMercadoTagline.
  ///
  /// In es, this message translates to:
  /// **'Adivina el país con pistas'**
  String get gameMercadoTagline;

  /// No description provided for @gameMercadoHelp.
  ///
  /// In es, this message translates to:
  /// **'Adivina el país del día. Empiezas con una pista y cada fallo descubre la siguiente.\n\nCuantas menos pistas necesites, más puntos.'**
  String get gameMercadoHelp;

  /// No description provided for @gameMemoria.
  ///
  /// In es, this message translates to:
  /// **'Memoria'**
  String get gameMemoria;

  /// No description provided for @gameMemoriaTagline.
  ///
  /// In es, this message translates to:
  /// **'Cada país con su capital'**
  String get gameMemoriaTagline;

  /// No description provided for @gameMemoriaHelp.
  ///
  /// In es, this message translates to:
  /// **'Da la vuelta a dos cartas: si son un país y su capital, se quedan descubiertas.\n\nCuantos menos movimientos, más puntos. Puedes jugar las veces que quieras: cuenta la mejor.'**
  String get gameMemoriaHelp;

  /// No description provided for @gameSerpiente.
  ///
  /// In es, this message translates to:
  /// **'Serpiente'**
  String get gameSerpiente;

  /// No description provided for @gameSerpienteTagline.
  ///
  /// In es, this message translates to:
  /// **'Come, crece y no choques'**
  String get gameSerpienteTagline;

  /// No description provided for @gameSerpienteHelp.
  ///
  /// In es, this message translates to:
  /// **'Desliza el dedo para girar. Come para crecer y no choques con los bordes, los obstáculos ni contigo.\n\nPuedes jugar las veces que quieras: cuenta tu mejor partida del día.'**
  String get gameSerpienteHelp;

  /// No description provided for @sedesPlaced.
  ///
  /// In es, this message translates to:
  /// **'{placed} de {total} oficinas'**
  String sedesPlaced(int placed, int total);

  /// No description provided for @sedesConflict.
  ///
  /// In es, this message translates to:
  /// **'Hay oficinas que se pisan: misma fila, columna, región o tocándose.'**
  String get sedesConflict;

  /// No description provided for @sedesCellLabel.
  ///
  /// In es, this message translates to:
  /// **'Fila {row}, columna {col}, región {region}'**
  String sedesCellLabel(int row, int col, int region);

  /// No description provided for @sedesMarkSede.
  ///
  /// In es, this message translates to:
  /// **'oficina'**
  String get sedesMarkSede;

  /// No description provided for @sedesMarkCross.
  ///
  /// In es, this message translates to:
  /// **'descartada'**
  String get sedesMarkCross;

  /// No description provided for @sedesMarkEmpty.
  ///
  /// In es, this message translates to:
  /// **'vacía'**
  String get sedesMarkEmpty;

  /// No description provided for @sudokuNotes.
  ///
  /// In es, this message translates to:
  /// **'Notas'**
  String get sudokuNotes;

  /// No description provided for @sudokuErase.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get sudokuErase;

  /// No description provided for @sudokuCellLabel.
  ///
  /// In es, this message translates to:
  /// **'Fila {row}, columna {col}'**
  String sudokuCellLabel(int row, int col);

  /// No description provided for @crosswordAcross.
  ///
  /// In es, this message translates to:
  /// **'Horizontal'**
  String get crosswordAcross;

  /// No description provided for @crosswordDown.
  ///
  /// In es, this message translates to:
  /// **'Vertical'**
  String get crosswordDown;

  /// No description provided for @crosswordWords.
  ///
  /// In es, this message translates to:
  /// **'{solved} de {total} palabras'**
  String crosswordWords(int solved, int total);

  /// No description provided for @mercadoHint.
  ///
  /// In es, this message translates to:
  /// **'Pista {n}'**
  String mercadoHint(int n);

  /// No description provided for @mercadoGuessHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe un país'**
  String get mercadoGuessHint;

  /// No description provided for @mercadoTry.
  ///
  /// In es, this message translates to:
  /// **'Probar'**
  String get mercadoTry;

  /// No description provided for @mercadoTriesLeft.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Te queda 1 intento} other{Te quedan {count} intentos}}'**
  String mercadoTriesLeft(int count);

  /// No description provided for @mercadoAnswer.
  ///
  /// In es, this message translates to:
  /// **'Era {country}'**
  String mercadoAnswer(String country);

  /// No description provided for @mercadoAlready.
  ///
  /// In es, this message translates to:
  /// **'Ya lo has probado'**
  String get mercadoAlready;

  /// No description provided for @mercadoUnknown.
  ///
  /// In es, this message translates to:
  /// **'Elige un país de la lista'**
  String get mercadoUnknown;

  /// No description provided for @memoryMoves.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 movimiento} other{{count} movimientos}}'**
  String memoryMoves(int count);

  /// No description provided for @memoryPairs.
  ///
  /// In es, this message translates to:
  /// **'{found} de {total} parejas'**
  String memoryPairs(int found, int total);

  /// No description provided for @memoryCardHidden.
  ///
  /// In es, this message translates to:
  /// **'Carta {n}, boca abajo'**
  String memoryCardHidden(int n);

  /// No description provided for @snakeStart.
  ///
  /// In es, this message translates to:
  /// **'Toca para empezar'**
  String get snakeStart;

  /// No description provided for @snakeSwipe.
  ///
  /// In es, this message translates to:
  /// **'Desliza para girar'**
  String get snakeSwipe;

  /// No description provided for @snakeBest.
  ///
  /// In es, this message translates to:
  /// **'Tu mejor hoy: {points}'**
  String snakeBest(int points);

  /// No description provided for @snakeScore.
  ///
  /// In es, this message translates to:
  /// **'{points, plural, =1{1 pieza} other{{points} piezas}}'**
  String snakeScore(int points);

  /// No description provided for @snakePaused.
  ///
  /// In es, this message translates to:
  /// **'En pausa'**
  String get snakePaused;

  /// No description provided for @notifShared.
  ///
  /// In es, this message translates to:
  /// **'{name} compartió tu publicación'**
  String notifShared(String name);

  /// No description provided for @notifSharedMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más compartieron tu publicación'**
  String notifSharedMany(String name, int others);

  /// No description provided for @notifChallenge.
  ///
  /// In es, this message translates to:
  /// **'{name} te reta en {game}'**
  String notifChallenge(String name, String game);

  /// No description provided for @notifChallengeMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más te retan en {game}'**
  String notifChallengeMany(String name, int others, String game);

  /// No description provided for @notifChallengeWon.
  ///
  /// In es, this message translates to:
  /// **'{name} ha superado tu marca en {game}'**
  String notifChallengeWon(String name, String game);

  /// No description provided for @notifChallengeLost.
  ///
  /// In es, this message translates to:
  /// **'{name} ha jugado {game}: sigues por delante'**
  String notifChallengeLost(String name, String game);

  /// No description provided for @notifEventSignup.
  ///
  /// In es, this message translates to:
  /// **'{name} se ha apuntado a «{title}»'**
  String notifEventSignup(String name, String title);

  /// No description provided for @notifEventSignupMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más se han apuntado a «{title}»'**
  String notifEventSignupMany(String name, int others, String title);

  /// No description provided for @notifEventSpot.
  ///
  /// In es, this message translates to:
  /// **'¡Tienes plaza en «{title}»!'**
  String notifEventSpot(String title);

  /// No description provided for @notifClubMember.
  ///
  /// In es, this message translates to:
  /// **'{name} se ha unido a {club}'**
  String notifClubMember(String name, String club);

  /// No description provided for @notifClubMemberMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más se han unido a {club}'**
  String notifClubMemberMany(String name, int others, String club);

  /// No description provided for @notifClubRequest.
  ///
  /// In es, this message translates to:
  /// **'{name} quiere entrar en {club}'**
  String notifClubRequest(String name, String club);

  /// No description provided for @notifClubRequestMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others, plural, =1{1 persona más} other{{others} personas más}} quieren entrar en {club}'**
  String notifClubRequestMany(String name, int others, String club);

  /// No description provided for @notifClubAccepted.
  ///
  /// In es, this message translates to:
  /// **'Ya eres miembro de {club}'**
  String notifClubAccepted(String club);

  /// No description provided for @alertMessageFrom.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha escrito'**
  String alertMessageFrom(String name);

  /// No description provided for @alertOpen.
  ///
  /// In es, this message translates to:
  /// **'Abrir'**
  String get alertOpen;

  /// No description provided for @prefPushGames.
  ///
  /// In es, this message translates to:
  /// **'Retos de pasatiempos'**
  String get prefPushGames;

  /// No description provided for @prefSounds.
  ///
  /// In es, this message translates to:
  /// **'Sonidos'**
  String get prefSounds;

  /// No description provided for @prefSoundsHelp.
  ///
  /// In es, this message translates to:
  /// **'Al enviar un mensaje, recomendar, apuntarte o terminar un pasatiempo. Respetan el modo silencio.'**
  String get prefSoundsHelp;

  /// No description provided for @prefInAppAlerts.
  ///
  /// In es, this message translates to:
  /// **'Avisos dentro de la app'**
  String get prefInAppAlerts;

  /// No description provided for @prefInAppAlertsHelp.
  ///
  /// In es, this message translates to:
  /// **'Mientras usas la app, un aviso discreto cuando alguien interactúa contigo.'**
  String get prefInAppAlertsHelp;

  /// No description provided for @linkCopied.
  ///
  /// In es, this message translates to:
  /// **'Enlace copiado'**
  String get linkCopied;

  /// No description provided for @shareExternalHint.
  ///
  /// In es, this message translates to:
  /// **'Envía un enlace con vista previa por WhatsApp, LinkedIn, correo…'**
  String get shareExternalHint;

  /// No description provided for @copyLink.
  ///
  /// In es, this message translates to:
  /// **'Copiar enlace'**
  String get copyLink;

  /// No description provided for @savePost.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get savePost;

  /// No description provided for @savePostHint.
  ///
  /// In es, this message translates to:
  /// **'Para leerla después en «Guardados». Solo lo ves tú.'**
  String get savePostHint;

  /// No description provided for @unsavePost.
  ///
  /// In es, this message translates to:
  /// **'Quitar de guardados'**
  String get unsavePost;

  /// No description provided for @postSaved.
  ///
  /// In es, this message translates to:
  /// **'Guardada. La tienes en «Guardados».'**
  String get postSaved;

  /// No description provided for @postUnsaved.
  ///
  /// In es, this message translates to:
  /// **'Quitada de guardados'**
  String get postUnsaved;

  /// No description provided for @shareTitleEvent.
  ///
  /// In es, this message translates to:
  /// **'{title} · evento de {name} en ICEX Atlas'**
  String shareTitleEvent(String title, String name);

  /// No description provided for @shareTitleJob.
  ///
  /// In es, this message translates to:
  /// **'{title} · oferta de {name} en ICEX Atlas'**
  String shareTitleJob(String title, String name);

  /// No description provided for @shareTitleNews.
  ///
  /// In es, this message translates to:
  /// **'{title} · ICEX Alumni'**
  String shareTitleNews(String title);

  /// No description provided for @shareTitlePost.
  ///
  /// In es, this message translates to:
  /// **'Publicación de {name} en ICEX Atlas'**
  String shareTitlePost(String name);

  /// No description provided for @shareTitleProfile.
  ///
  /// In es, this message translates to:
  /// **'{name} en ICEX Atlas'**
  String shareTitleProfile(String name);

  /// No description provided for @shareTitleClub.
  ///
  /// In es, this message translates to:
  /// **'{name} · club de ICEX Alumni'**
  String shareTitleClub(String name);

  /// No description provided for @notifMention.
  ///
  /// In es, this message translates to:
  /// **'{name} te mencionó en una publicación'**
  String notifMention(String name);

  /// No description provided for @notifMentionMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más te mencionaron en publicaciones'**
  String notifMentionMany(String name, int others);

  /// No description provided for @mentionSomeone.
  ///
  /// In es, this message translates to:
  /// **'Mencionar a alguien o a un club'**
  String get mentionSomeone;

  /// No description provided for @mentionNoResults.
  ///
  /// In es, this message translates to:
  /// **'Nadie con ese nombre. Sigue escribiendo o borra la @.'**
  String get mentionNoResults;

  /// No description provided for @mentionInYourNetwork.
  ///
  /// In es, this message translates to:
  /// **'Tu red'**
  String get mentionInYourNetwork;

  /// No description provided for @savedTitle.
  ///
  /// In es, this message translates to:
  /// **'Guardados'**
  String get savedTitle;

  /// No description provided for @savedSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Publicaciones, ofertas y eventos para leer después. Solo los ves tú.'**
  String get savedSubtitle;

  /// No description provided for @savedEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no has guardado nada. Toca ⋯ en una publicación y elige «Guardar».'**
  String get savedEmpty;

  /// No description provided for @contactTitle.
  ///
  /// In es, this message translates to:
  /// **'Información de contacto'**
  String get contactTitle;

  /// No description provided for @contactEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar contacto'**
  String get contactEdit;

  /// No description provided for @contactEmpty.
  ///
  /// In es, this message translates to:
  /// **'No comparte datos de contacto contigo.'**
  String get contactEmpty;

  /// No description provided for @contactEmptySelf.
  ///
  /// In es, this message translates to:
  /// **'Añade tu email, teléfono, LinkedIn o web para que otros alumni puedan contactarte.'**
  String get contactEmptySelf;

  /// No description provided for @contactEmail.
  ///
  /// In es, this message translates to:
  /// **'Email'**
  String get contactEmail;

  /// No description provided for @contactPhone.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get contactPhone;

  /// No description provided for @contactWeb.
  ///
  /// In es, this message translates to:
  /// **'Web'**
  String get contactWeb;

  /// No description provided for @contactPrivacyHint.
  ///
  /// In es, this message translates to:
  /// **'Por defecto, el email y el teléfono solo los ven quienes te siguen. Lo cambias en Ajustes › Privacidad.'**
  String get contactPrivacyHint;

  /// No description provided for @contactLinkedinHint.
  ///
  /// In es, this message translates to:
  /// **'Por ejemplo, linkedin.com/in/tu-nombre'**
  String get contactLinkedinHint;

  /// No description provided for @contactInvalidEmail.
  ///
  /// In es, this message translates to:
  /// **'Escribe un email válido'**
  String get contactInvalidEmail;

  /// No description provided for @contactInvalidPhone.
  ///
  /// In es, this message translates to:
  /// **'Escribe un teléfono válido (con prefijo si es de fuera de España)'**
  String get contactInvalidPhone;

  /// No description provided for @contactInvalidLinkedin.
  ///
  /// In es, this message translates to:
  /// **'Pega el enlace de tu perfil de LinkedIn'**
  String get contactInvalidLinkedin;

  /// No description provided for @contactInvalidWeb.
  ///
  /// In es, this message translates to:
  /// **'Escribe una dirección web válida'**
  String get contactInvalidWeb;

  /// No description provided for @notifMentionComment.
  ///
  /// In es, this message translates to:
  /// **'{name} te mencionó en un comentario'**
  String notifMentionComment(String name);

  /// No description provided for @notifReply.
  ///
  /// In es, this message translates to:
  /// **'{name} también comentó en una publicación que comentaste'**
  String notifReply(String name);

  /// No description provided for @notifReplyMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más también comentaron en una publicación que comentaste'**
  String notifReplyMany(String name, int others);

  /// No description provided for @notifNetworkPost.
  ///
  /// In es, this message translates to:
  /// **'{name} ha publicado: «{excerpt}»'**
  String notifNetworkPost(String name, String excerpt);

  /// No description provided for @notifNetworkPostPlain.
  ///
  /// In es, this message translates to:
  /// **'{name} ha publicado algo nuevo'**
  String notifNetworkPostPlain(String name);

  /// No description provided for @notifClubPost.
  ///
  /// In es, this message translates to:
  /// **'{name} ha publicado en {club}'**
  String notifClubPost(String name, String club);

  /// No description provided for @notifClubPostMany.
  ///
  /// In es, this message translates to:
  /// **'{name} y {others} más han publicado en {club}'**
  String notifClubPostMany(String name, int others, String club);

  /// No description provided for @notifEventNew.
  ///
  /// In es, this message translates to:
  /// **'Nuevo evento en {club}: «{title}»'**
  String notifEventNew(String club, String title);

  /// No description provided for @notifEventReminder.
  ///
  /// In es, this message translates to:
  /// **'«{title}» es pronto: no te lo pierdas'**
  String notifEventReminder(String title);

  /// No description provided for @prefPushNetwork.
  ///
  /// In es, this message translates to:
  /// **'Publicaciones de tu red y tus clubs'**
  String get prefPushNetwork;

  /// No description provided for @prefPushNetworkHelp.
  ///
  /// In es, this message translates to:
  /// **'Cuando alguien a quien sigues o un club tuyo publica algo'**
  String get prefPushNetworkHelp;

  /// No description provided for @chatReply.
  ///
  /// In es, this message translates to:
  /// **'Responder'**
  String get chatReply;

  /// No description provided for @chatReplyingTo.
  ///
  /// In es, this message translates to:
  /// **'Respondiendo a {name}'**
  String chatReplyingTo(String name);

  /// No description provided for @chatReplyCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar respuesta'**
  String get chatReplyCancel;

  /// No description provided for @chatQuotedMessage.
  ///
  /// In es, this message translates to:
  /// **'Mensaje citado de {name}: {text}'**
  String chatQuotedMessage(String name, String text);

  /// No description provided for @chatYou.
  ///
  /// In es, this message translates to:
  /// **'Tú'**
  String get chatYou;

  /// No description provided for @orientadorChatTitle.
  ///
  /// In es, this message translates to:
  /// **'Pregunta al orientador'**
  String get orientadorChatTitle;

  /// No description provided for @orientadorChatCta.
  ///
  /// In es, this message translates to:
  /// **'Cuéntale tu caso a la IA'**
  String get orientadorChatCta;

  /// No description provided for @orientadorChatCtaSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Haz preguntas más concretas y conversa con el orientador.'**
  String get orientadorChatCtaSubtitle;

  /// No description provided for @orientadorChatNew.
  ///
  /// In es, this message translates to:
  /// **'Nueva conversación'**
  String get orientadorChatNew;

  /// No description provided for @orientadorChatHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu pregunta…'**
  String get orientadorChatHint;

  /// No description provided for @orientadorChatIntro.
  ///
  /// In es, this message translates to:
  /// **'Cuéntame tu situación con tus palabras y te ayudo a ordenar los siguientes pasos. Las respuestas son orientativas.'**
  String get orientadorChatIntro;

  /// No description provided for @orientadorChatExample1.
  ///
  /// In es, this message translates to:
  /// **'¿Cómo preparo la entrevista de Fase II?'**
  String get orientadorChatExample1;

  /// No description provided for @orientadorChatExample2.
  ///
  /// In es, this message translates to:
  /// **'Quiero cambiar de sector al acabar la beca, ¿por dónde empiezo?'**
  String get orientadorChatExample2;

  /// No description provided for @orientadorChatExample3.
  ///
  /// In es, this message translates to:
  /// **'¿Qué debo saber antes de mudarme a mi país de destino?'**
  String get orientadorChatExample3;

  /// No description provided for @orientadorChatThinking.
  ///
  /// In es, this message translates to:
  /// **'El orientador está escribiendo…'**
  String get orientadorChatThinking;

  /// No description provided for @searchIntro.
  ///
  /// In es, this message translates to:
  /// **'Dime qué necesitas y te recomiendo publicaciones de la comunidad. Después, afina hasta dar con ello.'**
  String get searchIntro;

  /// No description provided for @searchHint.
  ///
  /// In es, this message translates to:
  /// **'Ej.: prácticas en México'**
  String get searchHint;

  /// No description provided for @searchHintRefine.
  ///
  /// In es, this message translates to:
  /// **'Añade algo más para afinar…'**
  String get searchHintRefine;

  /// No description provided for @searchSend.
  ///
  /// In es, this message translates to:
  /// **'Buscar'**
  String get searchSend;

  /// No description provided for @searchRestart.
  ///
  /// In es, this message translates to:
  /// **'Empezar de nuevo'**
  String get searchRestart;

  /// No description provided for @searchRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar «{criterion}»'**
  String searchRemove(String criterion);

  /// No description provided for @searchFound.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{He encontrado 1 publicación.} other{He encontrado {count} publicaciones.}}'**
  String searchFound(int count);

  /// No description provided for @searchRefine.
  ///
  /// In es, this message translates to:
  /// **'¿Afinamos?'**
  String get searchRefine;

  /// No description provided for @searchEmpty.
  ///
  /// In es, this message translates to:
  /// **'No hay publicaciones con todo eso. Quita algún filtro o prueba con otras palabras.'**
  String get searchEmpty;

  /// No description provided for @searchNotUnderstood.
  ///
  /// In es, this message translates to:
  /// **'Necesito alguna pista más: un país, un sector, un tema…'**
  String get searchNotUnderstood;

  /// No description provided for @searchExamples.
  ///
  /// In es, this message translates to:
  /// **'Prueba con'**
  String get searchExamples;

  /// No description provided for @searchExample1.
  ///
  /// In es, this message translates to:
  /// **'Ofertas en Alemania'**
  String get searchExample1;

  /// No description provided for @searchExample2.
  ///
  /// In es, this message translates to:
  /// **'Eventos de energía'**
  String get searchExample2;

  /// No description provided for @searchExample3.
  ///
  /// In es, this message translates to:
  /// **'Preparar la Fase II'**
  String get searchExample3;

  /// No description provided for @searchExample4.
  ///
  /// In es, this message translates to:
  /// **'Distribuidores en México'**
  String get searchExample4;

  /// No description provided for @searchLastDay.
  ///
  /// In es, this message translates to:
  /// **'Desde ayer'**
  String get searchLastDay;

  /// No description provided for @searchLastWeek.
  ///
  /// In es, this message translates to:
  /// **'Última semana'**
  String get searchLastWeek;

  /// No description provided for @searchLastMonth.
  ///
  /// In es, this message translates to:
  /// **'Último mes'**
  String get searchLastMonth;

  /// No description provided for @searchLastYear.
  ///
  /// In es, this message translates to:
  /// **'Último año'**
  String get searchLastYear;

  /// No description provided for @searchTypeGeneral.
  ///
  /// In es, this message translates to:
  /// **'Publicaciones generales'**
  String get searchTypeGeneral;

  /// No description provided for @searchTypeEvent.
  ///
  /// In es, this message translates to:
  /// **'Eventos'**
  String get searchTypeEvent;

  /// No description provided for @searchTypeJob.
  ///
  /// In es, this message translates to:
  /// **'Ofertas'**
  String get searchTypeJob;

  /// No description provided for @searchTypeAchievement.
  ///
  /// In es, this message translates to:
  /// **'Logros'**
  String get searchTypeAchievement;

  /// No description provided for @searchTypeNews.
  ///
  /// In es, this message translates to:
  /// **'Comunicados'**
  String get searchTypeNews;

  /// No description provided for @searchFacet.
  ///
  /// In es, this message translates to:
  /// **'{label} · {count}'**
  String searchFacet(String label, int count);
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
