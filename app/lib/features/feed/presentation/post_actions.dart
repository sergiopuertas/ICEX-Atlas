import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/share/share_links.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/application/post_interactions.dart';
import 'package:icex_atlas/features/feed/application/post_lists.dart';
import 'package:icex_atlas/features/feed/domain/mentions.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/feed/presentation/compose_page.dart';
import 'package:icex_atlas/features/feed/presentation/post_card.dart';
import 'package:icex_atlas/features/social/data/social_repository.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';
import 'package:icex_atlas/shared/widgets/person_tile.dart';
import 'package:icex_atlas/shared/widgets/share_link.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

/// PostCard conectada al estado compartido de publicaciones (Inicio, perfil y detalle ven
/// siempre la misma versión: recomendaciones, comentarios y borrados).
class ConnectedPostCard extends ConsumerWidget {
  const ConnectedPostCard({
    required this.post,
    this.flat = false,
    this.onComment,
    this.fullText = false,
    super.key,
  });

  final Post post;
  final bool flat;
  final bool fullText;

  /// Por defecto abre el detalle con comentarios. En el propio detalle, enfoca el campo.
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(postOverridesProvider.select((s) => s.resolve(post)));
    if (p == null) return const SizedBox.shrink(); // borrada
    final myId = ref.watch(sessionUserIdProvider);
    final isOwn = p.autor.userId == myId;
    final l = AppLocalizations.of(context);
    return PostCard(
      post: p,
      isOwn: isOwn,
      flat: flat,
      fullText: fullText,
      onRecommend: () =>
          _guard(context, l, ref.read(postOverridesProvider.notifier).toggleRecommend(p)),
      onComment: onComment ?? () => context.push(Routes.post(p.id)),
      onShare: () => showShareSheet(context, ref, p),
      onMore: () => _showOptions(context, ref, p, isOwn: isOwn),
      onSignup: () => _guard(context, l, ref.read(postOverridesProvider.notifier).toggleSignup(p)),
      onShowSignups: () => _showSignups(context, ref, p),
      onAddAfterPhotos: () => _addAfterPhotos(context, ref, p),
    );
  }

  Future<void> _showSignups(BuildContext context, WidgetRef ref, Post p) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          builder: (_, scroll) => _SignupsList(postId: p.id, scroll: scroll),
        ),
      );

  Future<void> _addAfterPhotos(BuildContext context, WidgetRef ref, Post p) async {
    final l = AppLocalizations.of(context);
    final files = await ImagePicker().pickMultiImage(limit: 6, requestFullMetadata: false);
    if (files.isEmpty || !context.mounted) return;
    showSnack(context, l.uploading);
    try {
      final images = [for (final f in files.take(6)) await normalizeImage(await f.readAsBytes())];
      await ref.read(postOverridesProvider.notifier).addAfterPhotos(p, images);
    } on ImageDecodeException {
      if (context.mounted) showSnack(context, l.imageUnreadable);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }

  Future<void> _showOptions(
    BuildContext context,
    WidgetRef ref,
    Post p, {
    required bool isOwn,
  }) async {
    final l = AppLocalizations.of(context);
    final shareOutside = ref.read(shareLinksProvider).enabled;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (p.texto.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: Text(l.copyText),
                onTap: () => Navigator.pop(c, 'copy'),
              ),
            ListTile(
              key: const Key('post-save'),
              leading: Icon(p.guardado ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
              title: Text(p.guardado ? l.unsavePost : l.savePost),
              subtitle: p.guardado ? null : Text(l.savePostHint),
              onTap: () => Navigator.pop(c, 'save'),
            ),
            // Compartir fuera de la app: oculto mientras el dominio de los enlaces no funcione
            // (AppEnv.externalShare). El código se mantiene para volver a encenderlo.
            if (shareOutside) ...[
              ListTile(
                leading: const Icon(Icons.ios_share),
                title: Text(l.shareExternal),
                onTap: () => Navigator.pop(c, 'external'),
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: Text(l.copyLink),
                onTap: () => Navigator.pop(c, 'link'),
              ),
            ],
            if (isOwn)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: IcexColors.destructive),
                title: Text(l.deletePost, style: const TextStyle(color: IcexColors.destructive)),
                onTap: () => Navigator.pop(c, 'delete'),
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(l.viewProfileOf(p.autor.nombre)),
                onTap: () => Navigator.pop(c, 'profile'),
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: Text(l.report),
                onTap: () => Navigator.pop(c, 'report'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: plainText(p.texto)));
        if (context.mounted) showSnack(context, l.copied);
      case 'save':
        final saving = !p.guardado;
        await _guard(context, l, ref.read(postOverridesProvider.notifier).toggleSaved(p));
        if (context.mounted) showSnack(context, saving ? l.postSaved : l.postUnsaved);
      case 'external':
        await _shareExternal(context, ref, p);
      case 'link':
        await copyLink(context, ref.read(shareLinksProvider).post(p.id));
      case 'delete':
        await _confirmDelete(context, ref, p);
      case 'profile':
        unawaited(context.push(Routes.profile(p.autor.slug)));
      case 'report':
        await showReportSheet(context, ref, ReportTarget.post, p.id);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Post p) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deletePost),
        content: Text(l.deletePostBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: IcexColors.destructive),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if ((ok ?? false) && context.mounted) {
      await _guard(context, l, ref.read(postOverridesProvider.notifier).delete(p));
    }
  }
}

Future<void> _guard(BuildContext context, AppLocalizations l, Future<void> f) async {
  try {
    await f;
  } on Object catch (e) {
    if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
  }
}

/// Fuera de la app se comparte un enlace a la publicación (con vista previa en WhatsApp,
/// LinkedIn, Mail…). Antes se pegaba el texto, sin forma de llegar a la publicación.
Future<void> _shareExternal(BuildContext context, WidgetRef ref, Post post) async {
  final l = AppLocalizations.of(context);
  final links = ref.read(shareLinksProvider);
  final title = shareTitleFor(l, post);
  if (!links.enabled) {
    final text = plainText(post.texto);
    final excerpt = text.length > 280 ? '${text.substring(0, 280)}…' : text;
    await SharePlus.instance.share(ShareParams(text: '$title\n\n$excerpt'));
    return;
  }
  await shareLink(context, link: links.post(post.id), title: title);
}

/// Primera línea del mensaje al compartir: «Cena de otoño · evento de Ana en ICEX Atlas».
String shareTitleFor(AppLocalizations l, Post post) => switch (post.tipo) {
  PostTipo.evento => l.shareTitleEvent(post.titulo ?? l.postTypeEvent, post.autor.nombre),
  PostTipo.oportunidadLaboral => l.shareTitleJob(post.titulo ?? l.composerOffer, post.autor.nombre),
  PostTipo.novedadOficial => l.shareTitleNews(post.titulo ?? ''),
  _ => l.shareTitlePost(post.autor.nombre),
};

/// Compartir: en la red (abre el compositor con la publicación citada) o fuera de la app.
Future<void> showShareSheet(BuildContext context, WidgetRef ref, Post post) async {
  final l = AppLocalizations.of(context);
  // Sin compartir fuera (AppEnv.externalShare) solo queda «en la red»: se va directo al
  // compositor en vez de abrir una hoja con una sola opción.
  final choice = !ref.read(shareLinksProvider).enabled
      ? 'red'
      : await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useRootNavigator: true,
          builder: (c) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.repeat_rounded),
                  title: Text(l.shareInNetwork),
                  subtitle: Text(l.shareInNetworkHint),
                  onTap: () => Navigator.pop(c, 'red'),
                ),
                ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: Text(l.shareExternal),
                  subtitle: Text(l.shareExternalHint),
                  onTap: () => Navigator.pop(c, 'fuera'),
                ),
                ListTile(
                  leading: const Icon(Icons.link_rounded),
                  title: Text(l.copyLink),
                  onTap: () => Navigator.pop(c, 'copiar'),
                ),
              ],
            ),
          ),
        );
  if (!context.mounted) return;
  if (choice == 'red') {
    // Se comparte siempre el original (no una cadena de compartidos).
    final original = post.compartido;
    final quoted = original ?? SharedPost(id: post.id, texto: post.texto, autor: post.autor);
    final published = await context.push<bool>(Routes.compose, extra: ComposeArgs(shared: quoted));
    if ((published ?? false) && context.mounted) showSnack(context, l.sharedDone);
  } else if (choice == 'fuera') {
    await _shareExternal(context, ref, post);
  } else if (choice == 'copiar') {
    await copyLink(context, ref.read(shareLinksProvider).post(post.id));
  }
}

Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref,
  ReportTarget target,
  String id,
) async {
  final l = AppLocalizations.of(context);
  final motivos = {
    ReportMotivo.spam: l.reportSpam,
    ReportMotivo.acoso: l.reportHarassment,
    ReportMotivo.contenidoInapropiado: l.reportInappropriate,
    ReportMotivo.datosPersonales: l.reportPersonalData,
    ReportMotivo.suplantacion: l.reportImpersonation,
    ReportMotivo.otro: l.reportOther,
  };
  final m = await showModalBottomSheet<ReportMotivo>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(title: Text(l.reportTitle, style: Theme.of(c).textTheme.titleMedium)),
          for (final e in motivos.entries)
            ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
        ],
      ),
    ),
  );
  if (m == null || !context.mounted) return;
  try {
    await ref.read(socialRepositoryProvider).report(target, id, m);
    if (context.mounted) showSnack(context, l.reportThanks);
  } on Object catch (e) {
    if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
  }
}

/// Quién se ha apuntado, por lotes.
class _SignupsList extends ConsumerWidget {
  const _SignupsList({required this.postId, required this.scroll});

  final String postId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void loadMore() => ref.read(postSignupsProvider(postId).notifier).loadMore().ignore();
    return switch (ref.watch(postSignupsProvider(postId))) {
      AsyncValue(:final value?) => LoadMoreOnScroll(
        onLoadMore: loadMore,
        child: ListView.builder(
          controller: scroll,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: value.items.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(l.activitySignupsTitle, style: Theme.of(context).textTheme.titleLarge),
              );
            }
            if (i <= value.items.length) return PersonTile(value.items[i - 1]);
            if (value.hasMore) return LoadMoreFooter(onLoadMore: loadMore);
            return value.items.isEmpty ? Text(l.activitySignupsEmpty) : const SizedBox.shrink();
          },
        ),
      ),
      AsyncValue(:final error?) => ErrorView(
        error: error,
        onRetry: () => ref.invalidate(postSignupsProvider(postId)),
      ),
      _ => const LoadingView(),
    };
  }
}
