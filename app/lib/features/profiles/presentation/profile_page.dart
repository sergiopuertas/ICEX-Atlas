import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/share/share_links.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/application/post_lists.dart';
import 'package:icex_atlas/features/feed/presentation/post_actions.dart';
import 'package:icex_atlas/features/profiles/application/profile_controller.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/features/profiles/domain/profile_completion.dart';
import 'package:icex_atlas/features/profiles/presentation/contact_widgets.dart';
import 'package:icex_atlas/features/profiles/presentation/experience_widgets.dart';
import 'package:icex_atlas/features/profiles/presentation/profile_completion_card.dart';
import 'package:icex_atlas/features/social/application/follow_sync.dart';
import 'package:icex_atlas/features/social/data/social_repository.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/badges.dart';
import 'package:icex_atlas/shared/widgets/brand.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/expandable_text.dart';
import 'package:icex_atlas/shared/widgets/follow_button.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';
import 'package:icex_atlas/shared/widgets/share_link.dart';

/// Perfil propio y ajeno, con la estructura de LinkedIn: portada, avatar superpuesto,
/// titular, cifras, acciones principales lado a lado, «Acerca de», trayectoria en línea de
/// tiempo y publicaciones.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final profile = ref.watch(profileControllerProvider(slug));
    final value = profile.value;
    void loadMore(ProfileDetail p) =>
        ref.read(userPostsProvider(p.card.userId).notifier).loadMore().ignore();
    return Scaffold(
      appBar: AppBar(
        title: Text(value?.card.nombre ?? ''),
        actions: [
          if (value != null && ref.watch(shareLinksProvider).enabled)
            ShareLinkButton(
              link: ref.watch(shareLinksProvider).profile(value.card.slug),
              title: l.shareTitleProfile(value.card.nombre),
            ),
          if (value?.isSelf ?? false) ...[
            IconButton(
              key: const Key('open-saved'),
              tooltip: l.savedTitle,
              icon: const Icon(Icons.bookmark_border_rounded),
              onPressed: () => context.push(Routes.saved),
            ),
            IconButton(
              tooltip: l.navSettings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push(Routes.settings),
            ),
          ] else if (value != null)
            PopupMenuButton<String>(
              tooltip: l.moreOptions,
              onSelected: (v) => switch (v) {
                'report' => showReportSheet(context, ref, ReportTarget.perfil, value.card.userId),
                _ => _confirmBlock(context, ref, value),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'report',
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(l.report),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: ListTile(
                    leading: const Icon(Icons.block, color: IcexColors.destructive),
                    title: Text(l.profileBlock),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: switch (profile) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(userPostsProvider(value.card.userId));
            final _ = await ref.refresh(profileControllerProvider(slug).future);
          },
          child: LoadMoreOnScroll(
            onLoadMore: () => loadMore(value),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverList.list(
                  children: [
                    _Header(p: value, slug: slug),
                    if ((value.bio ?? '').isNotEmpty)
                      _Section(
                        title: l.profileAbout,
                        child: ExpandableText(value.bio!, style: t.bodyLarge, trimLines: 4),
                      ),
                    if (value.experiences.isNotEmpty || value.isSelf)
                      _Section(
                        title: l.profileTrajectory,
                        // En tu propio perfil la trayectoria se edita aquí mismo, como en LinkedIn.
                        action: value.isSelf
                            ? IconButton(
                                key: const Key('profile-exp-add'),
                                tooltip: l.addExperience,
                                icon: const Icon(Icons.add),
                                onPressed: () => _ExperienceActions(ref, slug).edit(context),
                              )
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (value.experiences.isEmpty)
                              Text(l.experienceEmpty, style: t.bodySmall),
                            for (final (i, e) in value.experiences.indexed)
                              ExperienceTile(
                                e,
                                key: ValueKey(e.id),
                                last: i == value.experiences.length - 1,
                                onTap: value.isSelf
                                    ? () => _ExperienceActions(ref, slug).edit(context, e)
                                    : null,
                                trailing: value.isSelf
                                    ? Icon(
                                        Icons.edit_outlined,
                                        size: 20,
                                        semanticLabel: l.editExperience,
                                        color: IcexColors.mutedForeground,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    if (!value.contacto.isEmpty || value.isSelf)
                      _Section(
                        title: l.contactTitle,
                        action: value.isSelf
                            ? IconButton(
                                key: const Key('profile-contact-edit'),
                                tooltip: l.contactEdit,
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => context.push(Routes.editProfile),
                              )
                            : null,
                        child: ContactSection(contact: value.contacto, isSelf: value.isSelf),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                      child: Semantics(
                        header: true,
                        child: Text(l.profilePosts, style: t.titleMedium),
                      ),
                    ),
                  ],
                ),
                ...switch (ref.watch(userPostsProvider(value.card.userId))) {
                  AsyncValue(value: final posts?) when posts.items.isEmpty && !posts.hasMore => [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(l.profileNoPosts, style: t.bodyMedium),
                      ),
                    ),
                  ],
                  AsyncValue(value: final posts?) => [
                    SliverList.builder(
                      itemCount: posts.items.length,
                      itemBuilder: (_, i) => Padding(
                        key: ValueKey(posts.items[i].id),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ConnectedPostCard(post: posts.items[i], flat: true),
                      ),
                    ),
                    if (posts.hasMore)
                      SliverToBoxAdapter(child: LoadMoreFooter(onLoadMore: () => loadMore(value))),
                  ],
                  AsyncValue(:final error?) => [
                    SliverToBoxAdapter(
                      child: ErrorView(
                        error: error,
                        onRetry: () => ref.invalidate(userPostsProvider(value.card.userId)),
                      ),
                    ),
                  ],
                  _ => [const SliverToBoxAdapter(child: PostSkeleton())],
                },
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
        AsyncValue(:final error?) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(profileControllerProvider(slug)),
        ),
        _ => const LoadingView(),
      },
    );
  }

  Future<void> _confirmBlock(BuildContext context, WidgetRef ref, ProfileDetail p) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.profileBlock),
        content: Text(l.profileBlockConfirm(p.card.nombre)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: IcexColors.destructive),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.profileBlock),
          ),
        ],
      ),
    );
    if (!(ok ?? false) || !context.mounted) return;
    try {
      await ref.read(profileControllerProvider(slug).notifier).block();
      if (!context.mounted) return;
      showSnack(context, l.profileBlocked(p.card.nombre));
      context.canPop() ? context.pop() : context.go(Routes.home);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.p, required this.slug});

  final ProfileDetail p;
  final String slug;

  static const _cover = 96.0;
  static const _avatar = 100.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = applyFollow(ref.watch(followSyncProvider), p.card);
    Widget stat(int n, String label, {String? opens}) {
      final text = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: compactNumber(n),
              style: const TextStyle(fontWeight: FontWeight.w700, color: IcexColors.foreground),
            ),
            TextSpan(text: ' $label'),
          ],
        ),
        style: t.bodyMedium?.copyWith(color: IcexColors.mutedForeground),
      );
      if (opens == null) return text;
      // Zona táctil de 48 dp aunque el texto sea pequeño.
      return InkWell(
        key: Key('stat-$opens'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => context.push('/perfil/$slug/conexiones?ver=$opens'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(widthFactor: 1, child: text),
        ),
      );
    }

    return Material(
      color: IcexColors.card,
      shape: const Border(bottom: BorderSide(color: IcexColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _cover + _avatar / 2,
            child: Stack(
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _cover,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: icexHeroGradient),
                    child: ExcludeSemantics(child: CustomPaint(painter: GlobePainter.header())),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: IcexColors.card, shape: BoxShape.circle),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Avatar.of(c, size: _avatar, ring: true),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(c.nombre, style: t.headlineSmall)),
                if (c.headline.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(c.headline, style: t.bodyLarge),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PhaseBadge(c.fase),
                    PromoBadge(c.promocion),
                    if (p.followsMe && !p.isSelf)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(
                          color: IcexColors.muted,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(l.followsYou, style: t.bodySmall?.copyWith(fontSize: 11)),
                      ),
                  ],
                ),
                if (c.location.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: IcexColors.mutedForeground,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          c.location,
                          style: t.bodyMedium?.copyWith(color: IcexColors.mutedForeground),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    stat(c.seguidoresCount, l.followers.toLowerCase(), opens: 'seguidores'),
                    stat(c.siguiendoCount, l.following.toLowerCase(), opens: 'siguiendo'),
                    if (p.postsCount > 0) stat(p.postsCount, l.postsLabel),
                  ],
                ),
                const SizedBox(height: 14),
                if (p.isSelf) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(Routes.editProfile),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(l.profileEdit),
                    ),
                  ),
                  if (!ProfileCompletion.of(p).isComplete) ...[
                    const SizedBox(height: 12),
                    ProfileCompletionCard(completion: ProfileCompletion.of(p)),
                  ],
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: FollowButton(
                          following: c.isFollowing,
                          onPressed: () async {
                            try {
                              await ref
                                  .read(profileControllerProvider(slug).notifier)
                                  .toggleFollow();
                            } on Object catch (e) {
                              if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push(Routes.chatWith(c.userId)),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          icon: const Icon(Icons.send_outlined, size: 18),
                          label: Text(l.profileSendMessage, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Añadir, editar y borrar puestos desde tu propio perfil.
class _ExperienceActions {
  const _ExperienceActions(this.ref, this.slug);

  final WidgetRef ref;
  final String slug;

  Future<void> edit(BuildContext context, [Experience? initial]) async {
    final l = AppLocalizations.of(context);
    final controller = ref.read(profileControllerProvider(slug).notifier);
    Future<void> guarded(Future<void> Function() action) async {
      try {
        await action();
      } on Object catch (err) {
        if (context.mounted) showSnack(context, ErrorView.messageFor(l, err));
      }
    }

    final d = await showExperienceEditor(
      context,
      initial: initial,
      onDelete: initial == null
          ? null
          : () => guarded(() => controller.deleteExperience(initial.id)),
    );
    if (d == null) return;
    await guarded(
      () => controller.saveExperience(
        id: initial?.id,
        cargo: d.cargo,
        empresa: d.empresa,
        desde: d.desde,
        hasta: d.hasta,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Material(
      color: IcexColors.card,
      shape: const Border.symmetric(horizontal: BorderSide(color: IcexColors.border)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
                  ),
                ),
                ?action,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    ),
  );
}

/// Perfil por id de socio (al tocar una mención): busca el slug y abre el perfil.
class ProfileByIdPage extends ConsumerWidget {
  const ProfileByIdPage({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileByIdProvider(userId));
    return switch (profile) {
      AsyncData(:final value) => ProfilePage(slug: value.card.slug),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(error: error, onRetry: () => ref.invalidate(profileByIdProvider(userId))),
      ),
      _ => Scaffold(appBar: AppBar(), body: const LoadingView()),
    };
  }
}

// ignore: specify_nonobvious_property_types (tipo interno de Riverpod)
final profileByIdProvider = FutureProvider.autoDispose.family<ProfileDetail, String>(
  (ref, userId) => ref.watch(profilesRepositoryProvider).getProfile(userId: userId),
);
