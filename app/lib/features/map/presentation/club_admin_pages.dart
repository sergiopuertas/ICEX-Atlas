import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/map/application/club_lists.dart';
import 'package:icex_atlas/features/map/application/map_controller.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';
import 'package:icex_atlas/shared/widgets/person_tile.dart';

/// Solicitudes de entrada a un club (solo admins): aceptar o rechazar.
class ClubRequestsPage extends ConsumerWidget {
  const ClubRequestsPage({required this.clubId, super.key});

  final String clubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final requests = ref.watch(clubRequestsProvider(clubId));
    void loadMore() => ref.read(clubRequestsProvider(clubId).notifier).loadMore().ignore();
    Future<void> resolve(ClubRequest r, {required bool accept}) async {
      try {
        await ref
            .read(clubRequestsProvider(clubId).notifier)
            .resolve(r.user.userId, accept: accept);
        if (accept) ref.read(uiSoundsProvider).play(UiSound.success);
        ref
          ..invalidate(clubMembersProvider(clubId))
          ..invalidate(clubsListProvider);
        await ref.read(clubControllerProvider(clubId).notifier).reload();
      } on Object catch (e) {
        if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.clubRequests)),
      body: switch (requests) {
        AsyncData(:final value) when value.items.isEmpty && !value.hasMore => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l.clubRequestsEmpty, textAlign: TextAlign.center),
          ),
        ),
        AsyncData(:final value) => LoadMoreOnScroll(
          onLoadMore: loadMore,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: value.items.length + (value.hasMore ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == value.items.length) return LoadMoreFooter(onLoadMore: loadMore);
              final r = value.items[i];
              return IcexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PersonTile(r.user),
                    if (r.mensaje != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '«${r.mensaje!}»',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: Key('club-reject-${r.user.userId}'),
                            onPressed: () => resolve(r, accept: false),
                            child: Text(l.clubReject),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            key: Key('club-accept-${r.user.userId}'),
                            onPressed: () => resolve(r, accept: true),
                            child: Text(l.clubAccept),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        AsyncError(:final error) => ErrorView(error: error),
        _ => const LoadingView(),
      },
    );
  }
}

/// Miembros del club. Los admins pueden nombrar o quitar admins.
class ClubMembersPage extends ConsumerWidget {
  const ClubMembersPage({required this.clubId, super.key});

  final String clubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final members = ref.watch(clubMembersProvider(clubId));
    final iAmAdmin = ref.watch(clubControllerProvider(clubId)).value?.isAdmin ?? false;
    final myId = ref.watch(sessionUserIdProvider);
    void loadMore() => ref.read(clubMembersProvider(clubId).notifier).loadMore().ignore();
    Future<void> setRole(ClubMember m, {required bool admin}) async {
      try {
        await ref.read(clubMembersProvider(clubId).notifier).setRole(m.user.userId, admin: admin);
        await ref.read(clubControllerProvider(clubId).notifier).reload();
      } on Object catch (e) {
        if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.clubMembersTitle)),
      body: switch (members) {
        AsyncData(:final value) => LoadMoreOnScroll(
          onLoadMore: loadMore,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: value.items.length + (value.hasMore ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == value.items.length) return LoadMoreFooter(onLoadMore: loadMore);
              final m = value.items[i];
              return PersonTile(
                m.user,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.isAdmin)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(l.clubAdmins),
                        avatar: const Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: IcexColors.primary,
                        ),
                      ),
                    if (iAmAdmin && m.user.userId != myId)
                      PopupMenuButton<bool>(
                        key: Key('club-member-${m.user.userId}'),
                        onSelected: (admin) => setRole(m, admin: admin),
                        itemBuilder: (_) => [
                          if (m.isAdmin)
                            PopupMenuItem(value: false, child: Text(l.clubRemoveAdmin))
                          else
                            PopupMenuItem(value: true, child: Text(l.clubMakeAdmin)),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        AsyncError(:final error) => ErrorView(error: error),
        _ => const LoadingView(),
      },
    );
  }
}
