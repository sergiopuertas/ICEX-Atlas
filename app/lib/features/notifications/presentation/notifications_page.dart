import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/core/utils/time_ago.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/features/notifications/application/unread_counts.dart';
import 'package:icex_atlas/features/notifications/data/notifications_repository.dart';
import 'package:icex_atlas/features/notifications/domain/app_notification.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notifications_page.g.dart';

@riverpod
class NotificationsController extends _$NotificationsController {
  @override
  Future<NotificationsResult> build() => ref.watch(notificationsRepositoryProvider).list();

  final _loader = PageLoader();

  Future<void> loadMore() => _loader.run(() async {
    final cursor = state.value?.nextCursor;
    if (cursor == null || state.isLoading) return;
    final page = await ref.read(notificationsRepositoryProvider).list(cursor: cursor);
    final now = ref.mounted ? state.value : null;
    if (now == null || now.nextCursor != cursor) return;
    final all = now.append(page, idOf: (n) => n.id);
    state = AsyncData(
      NotificationsResult(
        items: all.items,
        nextCursor: all.nextCursor,
        firstPage: now.firstPage,
        unread: page.unread,
      ),
    );
  });

  void _markLocal(bool Function(AppNotification) which, {bool all = false}) {
    final v = state.value;
    if (v == null) return;
    final marked = v.items.where((n) => !n.leido && which(n)).length;
    final items = [
      for (final n in v.items)
        if (which(n)) n.markedRead() else n,
    ];
    state = AsyncData(
      NotificationsResult(
        items: items,
        nextCursor: v.nextCursor,
        firstPage: v.firstPage,
        unread: all ? 0 : (v.unread - marked).clamp(0, v.unread),
      ),
    );
  }

  /// Optimista: se marcan al instante y se sincroniza en segundo plano.
  Future<void> markAllRead() async {
    final before = state.value;
    _markLocal((_) => true, all: true);
    try {
      await ref.read(notificationsRepositoryProvider).markRead();
      if (ref.mounted) await ref.read(unreadProvider.notifier).refresh();
    } on Object {
      if (ref.mounted && before != null) state = AsyncData(before);
      rethrow;
    }
  }

  /// Marca como leída sin bloquear la navegación (un fallo de red ya no impide abrirla).
  void open(AppNotification n) {
    if (n.leido) return;
    _markLocal((x) => x.id == n.id);
    ref
        .read(notificationsRepositoryProvider)
        .markRead([n.id])
        .then(
          (_) => ref.mounted ? ref.read(unreadProvider.notifier).refresh() : null,
          onError: (Object _) {},
        )
        .ignore();
  }
}

/// Texto de una notificación agrupada: "Ana y 3 más recomendaron tu publicación".
String notificationText(AppLocalizations l, AppNotification n) {
  final name = n.actores.isEmpty ? 'Un alumni' : n.actores.first.nombre;
  final others = n.total - 1;
  return switch (n.tipo) {
    NotificationTipo.nuevoSeguidor =>
      others > 0 ? l.notifFollowMany(name, others) : l.notifFollow(name),
    NotificationTipo.recomendacion =>
      others > 0 ? l.notifRecommendationMany(name, others) : l.notifRecommendation(name),
    NotificationTipo.comentario =>
      others > 0 ? l.notifCommentMany(name, others) : l.notifComment(name),
    NotificationTipo.novedad => l.notifNews(n.payload['titulo'] as String? ?? ''),
    NotificationTipo.compartido =>
      others > 0 ? l.notifSharedMany(name, others) : l.notifShared(name),
    NotificationTipo.reto =>
      others > 0
          ? l.notifChallengeMany(name, others, _game(l, n))
          : l.notifChallenge(name, _game(l, n)),
    NotificationTipo.retoResultado =>
      n.payload['supera'] == true
          ? l.notifChallengeWon(name, _game(l, n))
          : l.notifChallengeLost(name, _game(l, n)),
    NotificationTipo.eventoInscripcion =>
      others > 0
          ? l.notifEventSignupMany(name, others, n.payload['titulo'] as String? ?? '')
          : l.notifEventSignup(name, n.payload['titulo'] as String? ?? ''),
    NotificationTipo.eventoPlaza => l.notifEventSpot(n.payload['titulo'] as String? ?? ''),
    NotificationTipo.clubMiembro =>
      others > 0
          ? l.notifClubMemberMany(name, others, n.payload['nombre'] as String? ?? '')
          : l.notifClubMember(name, n.payload['nombre'] as String? ?? ''),
    NotificationTipo.clubSolicitud =>
      others > 0
          ? l.notifClubRequestMany(name, others, n.payload['nombre'] as String? ?? '')
          : l.notifClubRequest(name, n.payload['nombre'] as String? ?? ''),
    NotificationTipo.clubAceptado => l.notifClubAccepted(n.payload['nombre'] as String? ?? ''),
    NotificationTipo.mencion when n.payload['en'] == 'comentario' => l.notifMentionComment(name),
    NotificationTipo.mencion =>
      others > 0 ? l.notifMentionMany(name, others) : l.notifMention(name),
    NotificationTipo.respuesta => others > 0 ? l.notifReplyMany(name, others) : l.notifReply(name),
    NotificationTipo.publicacionRed => switch ((n.payload['extracto'] as String? ?? '').trim()) {
      '' => l.notifNetworkPostPlain(name),
      final e => l.notifNetworkPost(name, e.length > 90 ? '${e.substring(0, 89)}…' : e),
    },
    NotificationTipo.clubPublicacion =>
      others > 0
          ? l.notifClubPostMany(name, others, n.payload['nombre'] as String? ?? '')
          : l.notifClubPost(name, n.payload['nombre'] as String? ?? ''),
    NotificationTipo.evento => l.notifEventNew(
      n.payload['nombre'] as String? ?? '',
      n.payload['titulo'] as String? ?? '',
    ),
    NotificationTipo.eventoRecordatorio => l.notifEventReminder(
      n.payload['titulo'] as String? ?? '',
    ),
    _ => l.notifGeneric,
  };
}

String _game(AppLocalizations l, AppNotification n) {
  final k = GameKind.parse(n.payload['juego'] as String?);
  return k == null ? l.gamesTitle.toLowerCase() : k.title(l);
}

IconData _typeIcon(NotificationTipo t) => switch (t) {
  NotificationTipo.nuevoSeguidor => Icons.person_add_alt_1_rounded,
  NotificationTipo.recomendacion => Icons.favorite_rounded,
  NotificationTipo.comentario => Icons.mode_comment_rounded,
  NotificationTipo.mensaje => Icons.chat_bubble_rounded,
  NotificationTipo.evento => Icons.event_rounded,
  NotificationTipo.novedad => Icons.campaign_rounded,
  NotificationTipo.sistema => Icons.info_rounded,
  NotificationTipo.compartido => Icons.repeat_rounded,
  NotificationTipo.reto => Icons.sports_esports_rounded,
  NotificationTipo.retoResultado => Icons.emoji_events_rounded,
  NotificationTipo.eventoInscripcion => Icons.how_to_reg_rounded,
  NotificationTipo.eventoPlaza => Icons.event_available_rounded,
  NotificationTipo.clubMiembro => Icons.groups_rounded,
  NotificationTipo.clubSolicitud => Icons.person_add_alt_1_rounded,
  NotificationTipo.clubAceptado => Icons.verified_rounded,
  NotificationTipo.mencion => Icons.alternate_email_rounded,
  NotificationTipo.respuesta => Icons.forum_rounded,
  NotificationTipo.publicacionRed => Icons.dynamic_feed_rounded,
  NotificationTipo.clubPublicacion => Icons.groups_2_rounded,
  NotificationTipo.eventoRecordatorio => Icons.alarm_rounded,
};

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final s = ref.watch(notificationsControllerProvider);
    final c = ref.read(notificationsControllerProvider.notifier);
    final hasUnread = (s.value?.unread ?? 0) > 0 || (s.value?.items.any((n) => !n.leido) ?? false);
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Semantics(header: true, child: Text(text, style: t.titleSmall)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notificationsTitle),
        actions: [
          // Icono con descripción: el texto «Marcar todo como leído» no cabía junto al
          // título en móviles pequeños o con letra grande.
          if (hasUnread)
            IconButton(
              tooltip: l.markAllRead,
              icon: const Icon(Icons.done_all_rounded),
              onPressed: () async {
                try {
                  await c.markAllRead();
                } on Object catch (e) {
                  if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
                }
              },
            ),
        ],
      ),
      body: switch (s) {
        AsyncValue(:final value?) when value.items.isEmpty => EmptyState(
          message: l.notificationsEmpty,
          icon: Icons.notifications_none,
        ),
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(notificationsControllerProvider.future),
          child: Builder(
            builder: (context) {
              final first = value.items.take(value.firstPage);
              final fresh = first.where((n) => !n.leido).toList();
              final old = [...first.where((n) => n.leido), ...value.items.skip(value.firstPage)];
              Widget tiles(List<AppNotification> items) => SliverList.builder(
                itemCount: items.length,
                itemBuilder: (_, i) =>
                    _NotificationTile(key: ValueKey(items[i].id), n: items[i], onOpen: c.open),
              );
              return LoadMoreOnScroll(
                onLoadMore: () => c.loadMore().ignore(),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (fresh.isNotEmpty) ...[
                      SliverToBoxAdapter(child: header(l.notificationsNew)),
                      tiles(fresh),
                    ],
                    if (old.isNotEmpty) ...[
                      SliverToBoxAdapter(child: header(l.notificationsEarlier)),
                      tiles(old),
                    ],
                    if (value.hasMore)
                      SliverToBoxAdapter(
                        child: LoadMoreFooter(onLoadMore: () => c.loadMore().ignore()),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              );
            },
          ),
        ),
        AsyncValue(:final error?) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(notificationsControllerProvider),
        ),
        _ => const LoadingView(),
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.onOpen, super.key});

  final AppNotification n;
  final ValueChanged<AppNotification> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final leading = n.actores.isNotEmpty
        ? Avatar.of(n.actores.first, size: 48, ring: true)
        : const CircleAvatar(
            radius: 24,
            backgroundColor: IcexColors.primary,
            foregroundColor: Colors.white,
            child: Icon(Icons.campaign_outlined),
          );
    return Material(
      color: n.leido ? IcexColors.card : IcexColors.primary.withValues(alpha: 0.04),
      child: InkWell(
        onTap: () {
          onOpen(n);
          unawaited(context.push(n.route));
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    leading,
                    if (n.actores.isNotEmpty)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: IcexColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(_typeIcon(n.tipo), size: 11, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notificationText(l, n),
                      style: t.bodyMedium?.copyWith(
                        fontWeight: n.leido ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(timeAgo(l, n.updatedAt), style: t.bodySmall),
                  ],
                ),
              ),
              if (!n.leido)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(left: 8),
                  decoration: const BoxDecoration(
                    color: IcexColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
