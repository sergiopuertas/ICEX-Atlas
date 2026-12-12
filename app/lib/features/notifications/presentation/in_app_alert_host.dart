import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/notifications/application/in_app_alerts.dart';
import 'package:icex_atlas/features/notifications/presentation/notifications_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';

/// Envuelve toda la app (`MaterialApp.builder`) y muestra arriba, sin bloquear nada, el
/// aviso de quien acaba de interactuar contigo. Se cierra solo, deslizando hacia arriba o
/// al tocarlo (que abre lo que corresponde).
class InAppAlertHost extends ConsumerStatefulWidget {
  const InAppAlertHost({required this.child, super.key});

  final Widget child;

  static const visibleFor = Duration(seconds: 5);

  @override
  ConsumerState<InAppAlertHost> createState() => _InAppAlertHostState();
}

class _InAppAlertHostState extends ConsumerState<InAppAlertHost> {
  Timer? _timer;
  InAppAlert? _shown;

  @override
  void initState() {
    super.initState();
    final router = ref.read(appRouterProvider);
    // El router avisa a veces en mitad de un build: se apunta la ruta justo después.
    void sync() => scheduleMicrotask(() {
      if (!mounted) return;
      final path = router.routerDelegate.currentConfiguration.uri.path;
      ref.read(currentLocationProvider.notifier).set(path);
    });

    router.routerDelegate.addListener(sync);
    _removeListener = () => router.routerDelegate.removeListener(sync);
  }

  late final VoidCallback _removeListener;

  @override
  void dispose() {
    _timer?.cancel();
    _removeListener();
    super.dispose();
  }

  void _dismiss() {
    _timer?.cancel();
    ref.read(inAppAlertsProvider.notifier).dismiss();
  }

  void _open(InAppAlert a) {
    _dismiss();
    unawaited(ref.read(appRouterProvider).push(a.route));
  }

  @override
  Widget build(BuildContext context) {
    final alert = ref.watch(inAppAlertsProvider);
    if (alert != null && !identical(alert, _shown)) {
      _timer?.cancel();
      _timer = Timer(InAppAlertHost.visibleFor, _dismiss);
      unawaited(HapticFeedback.lightImpact());
    }
    if (alert != null) _shown = alert;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => SlideTransition(
              position: Tween(begin: const Offset(0, -1.2), end: Offset.zero).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: alert == null
                ? const SizedBox.shrink()
                : Padding(
                    key: ValueKey(alert.key),
                    padding: EdgeInsets.fromLTRB(12, top + 8, 12, 0),
                    child: Dismissible(
                      key: ValueKey('d-${alert.key}'),
                      direction: DismissDirection.up,
                      onDismissed: (_) => _dismiss(),
                      child: _AlertCard(alert: alert, onTap: () => _open(alert)),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onTap});

  final InAppAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final (Widget leading, String title, String? body) = switch (alert) {
      NotificationAlert(:final notification) => (
        notification.actores.isEmpty
            ? const CircleAvatar(
                radius: 18,
                backgroundColor: IcexColors.primary,
                child: Icon(Icons.notifications_rounded, color: Colors.white, size: 20),
              )
            : Avatar.of(notification.actores.first, size: 36),
        notificationText(l, notification),
        null,
      ),
      MessageAlert(:final senderName, :final preview) => (
        const CircleAvatar(
          radius: 18,
          backgroundColor: IcexColors.primary,
          child: Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 18),
        ),
        l.alertMessageFrom(senderName),
        preview,
      ),
    };
    return Semantics(
      liveRegion: true,
      button: true,
      label: [title, ?body].join('. '),
      excludeSemantics: true,
      child: Material(
        elevation: 6,
        shadowColor: Colors.black26,
        color: IcexColors.card,
        borderRadius: BorderRadius.circular(IcexTheme.radius + 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(IcexTheme.radius + 2),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (body != null && body.isNotEmpty)
                        Text(
                          body,
                          style: t.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(l.alertOpen, style: t.labelLarge?.copyWith(color: IcexColors.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
