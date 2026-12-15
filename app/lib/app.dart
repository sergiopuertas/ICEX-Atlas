import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/presence/presence.dart';
import 'package:icex_atlas/core/push/push_service.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/share/deep_links.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/notifications/presentation/in_app_alert_host.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/system_nav_inset.dart';

class AtlasApp extends ConsumerWidget {
  const AtlasApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Servicios ligados a la sesión (heartbeat de presencia, push y reintento del outbox).
    ref
      ..watch(presenceProvider)
      ..watch(pushServiceProvider)
      ..watch(deepLinksProvider);
    return MaterialApp.router(
      title: 'ICEX Atlas',
      debugShowCheckedModeBanner: false,
      theme: IcexTheme.light(),
      routerConfig: ref.watch(appRouterProvider),
      builder: (_, child) =>
          InAppAlertHost(child: SystemNavInset(child: child ?? const SizedBox.shrink())),
      locale: const Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
