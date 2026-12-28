import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/features/feed/application/post_interactions.dart';
import 'package:icex_atlas/features/feed/application/saved_posts.dart';
import 'package:icex_atlas/features/feed/presentation/post_actions.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/brand.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';

/// «Guardados»: publicaciones, ofertas y eventos que el socio guardó para después.
/// Solo los ve él; el autor no recibe aviso.
class SavedPostsPage extends ConsumerWidget {
  const SavedPostsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final saved = ref.watch(savedPostsProvider);
    // Lo que se quita de guardados desde esta pantalla desaparece al momento.
    final overrides = ref.watch(postOverridesProvider);
    void loadMore() => ref.read(savedPostsProvider.notifier).loadMore().ignore();
    return Scaffold(
      appBar: AppBar(),
      body: switch (saved) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(savedPostsProvider.future),
          child: LoadMoreOnScroll(
            onLoadMore: loadMore,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                HeroHeader(title: l.savedTitle, subtitle: l.savedSubtitle),
                if (value.items.isEmpty && !value.hasMore)
                  EmptyState(message: l.savedEmpty, icon: Icons.bookmark_border_rounded),
                for (final p in value.items)
                  if (overrides.resolve(p)?.guardado ?? false)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ConnectedPostCard(key: ValueKey('saved-${p.id}'), post: p, flat: true),
                    ),
                if (value.hasMore) LoadMoreFooter(onLoadMore: loadMore),
              ],
            ),
          ),
        ),
        AsyncError(:final error) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(savedPostsProvider),
        ),
        _ => const LoadingView(),
      },
    );
  }
}
