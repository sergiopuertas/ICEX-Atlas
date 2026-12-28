import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/core/utils/time_ago.dart';
import 'package:icex_atlas/features/feed/application/post_lists.dart';
import 'package:icex_atlas/features/feed/domain/mentions.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/feed/presentation/mention_field.dart';
import 'package:icex_atlas/features/feed/presentation/news_page.dart';
import 'package:icex_atlas/features/feed/presentation/post_actions.dart';
import 'package:icex_atlas/features/social/data/social_repository.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/mention_text.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'post_detail_page.g.dart';

@riverpod
Future<Post> postDetail(Ref ref, String id) => ref.watch(feedRepositoryProvider).post(id);

/// Publicación con sus comentarios (deep link /post/:id desde notificaciones y push).
class PostDetailPage extends ConsumerStatefulWidget {
  const PostDetailPage({required this.postId, super.key});

  final String postId;

  @override
  ConsumerState<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends ConsumerState<PostDetailPage> {
  // Con menciones: «@» abre la lista de socios y clubs, como al publicar.
  final _text = MentionTextController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _pendingId;

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _loadMore() =>
      ref.read(commentsControllerProvider(widget.postId).notifier).loadMore().ignore();

  Future<void> _send() async {
    final v = _text.text.trim();
    if (v.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      _pendingId ??= ref.read(idGeneratorProvider).next();
      await ref
          .read(commentsControllerProvider(widget.postId).notifier)
          .add(
            _text.encodedText(v),
            id: _pendingId!,
            post: ref.read(postDetailProvider(widget.postId)).value,
          );
      _pendingId = null;
      _text
        ..clear()
        ..draft.clear();
      // Mostrar el comentario recién publicado.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final post = ref.watch(postDetailProvider(widget.postId));
    final comments = ref.watch(commentsControllerProvider(widget.postId));
    return Scaffold(
      appBar: AppBar(title: Text(l.postTitle)),
      body: switch (post) {
        AsyncError(:final error) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(postDetailProvider(widget.postId)),
        ),
        AsyncData(:final value) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(commentsControllerProvider(widget.postId));
                  final _ = await ref.refresh(postDetailProvider(widget.postId).future);
                },
                child: LoadMoreOnScroll(
                  onLoadMore: _loadMore,
                  child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverList.list(
                        children: [
                          if (value.tipo == PostTipo.novedadOficial)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: NewsCard(post: value),
                            )
                          else
                            ConnectedPostCard(
                              post: value,
                              flat: true,
                              fullText: true,
                              onComment: _focus.requestFocus,
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            child: Semantics(
                              header: true,
                              child: Text(l.commentsTitle, style: t.titleSmall),
                            ),
                          ),
                        ],
                      ),
                      ...switch (comments) {
                        AsyncData(:final value) when value.items.isEmpty && !value.hasMore => [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 36,
                                    color: IcexColors.mutedForeground,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    l.noComments,
                                    style: t.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        AsyncData(:final value) => [
                          SliverList.builder(
                            itemCount: value.items.length,
                            itemBuilder: (_, i) => _CommentTile(
                              value.items[i],
                              key: ValueKey(value.items[i].id),
                              postId: widget.postId,
                            ),
                          ),
                          if (value.hasMore)
                            SliverToBoxAdapter(child: LoadMoreFooter(onLoadMore: _loadMore)),
                        ],
                        AsyncError(:final error) => [
                          SliverToBoxAdapter(
                            child: ErrorView(
                              error: error,
                              onRetry: () =>
                                  ref.invalidate(commentsControllerProvider(widget.postId)),
                            ),
                          ),
                        ],
                        _ => [
                          const SliverToBoxAdapter(
                            child: Padding(padding: EdgeInsets.all(24), child: LoadingView()),
                          ),
                        ],
                      },
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ],
                  ),
                ),
              ),
            ),
            if (_text.activeQuery case final q?)
              MentionSuggestionsPanel(query: q.query, onPick: _text.insertMention),
            _CommentInput(controller: _text, focusNode: _focus, sending: _sending, onSend: _send),
          ],
        ),
        _ => const LoadingView(),
      },
    );
  }
}

/// Campo de comentario estilo Instagram: avatar propio, campo redondeado y «Publicar».
class _CommentInput extends ConsumerWidget {
  const _CommentInput({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final session = ref.watch(sessionControllerProvider);
    final me = session is SignedIn ? session.me.profile.card : null;
    final canSend = controller.text.trim().isNotEmpty && !sending;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: IcexColors.card,
        border: Border(top: BorderSide(color: IcexColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (me != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4, right: 8),
                  child: Avatar.of(me, size: 34),
                ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                      null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: l.commentHint,
                    isDense: true,
                    // 48 dp de alto mínimo (zona táctil recomendada).
                    constraints: const BoxConstraints(minHeight: 48),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(22)),
                      borderSide: BorderSide(color: IcexColors.border),
                    ),
                    enabledBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(22)),
                      borderSide: BorderSide(color: IcexColors.border),
                    ),
                    focusedBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(22)),
                      borderSide: BorderSide(color: IcexColors.primary),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: canSend ? onSend : null,
                style: TextButton.styleFrom(foregroundColor: IcexColors.primary),
                child: sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l.composerPublish),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends ConsumerWidget {
  const _CommentTile(this.c, {required this.postId, super.key});

  final Comment c;
  final String postId;

  /// Pulsación larga: copiar, y borrar el propio o denunciar el de otra persona.
  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final mine = ref.read(sessionUserIdProvider) == c.autor.userId;
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(l.copyText),
              onTap: () => Navigator.pop(s, 'copy'),
            ),
            if (mine)
              ListTile(
                key: const Key('comment-delete'),
                leading: const Icon(Icons.delete_outline, color: IcexColors.destructive),
                title: Text(l.commentDelete),
                onTap: () => Navigator.pop(s, 'delete'),
              )
            else
              ListTile(
                key: const Key('comment-report'),
                leading: const Icon(Icons.flag_outlined),
                title: Text(l.report),
                onTap: () => Navigator.pop(s, 'report'),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (v) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: plainText(c.texto)));
        if (context.mounted) showSnack(context, l.copied);
      case 'report':
        await showReportSheet(context, ref, ReportTarget.comentario, c.id);
      case 'delete':
        try {
          await ref
              .read(commentsControllerProvider(postId).notifier)
              .remove(c, post: ref.read(postDetailProvider(postId)).value);
          if (context.mounted) showSnack(context, l.commentDeleted);
        } on Object catch (e) {
          if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context);
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: l.moreOptions): () => unawaited(_actions(context, ref)),
      },
      child: GestureDetector(
        key: ValueKey('comment-${c.id}'),
        onLongPress: () => unawaited(_actions(context, ref)),
        child: _body(context, t),
      ),
    );
  }

  Widget _body(BuildContext context, TextTheme t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.push(Routes.profile(c.autor.slug)),
            child: Avatar.of(c.autor, size: 36, ring: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: IcexColors.muted,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(14),
                  topLeft: Radius.circular(4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(c.autor.nombre, style: t.titleSmall)),
                      Text(timeAgo(AppLocalizations.of(context), c.createdAt), style: t.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 2),
                  MentionText(c.texto, style: t.bodyMedium),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
