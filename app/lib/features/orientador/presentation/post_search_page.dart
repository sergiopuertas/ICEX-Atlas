import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/feed/presentation/post_actions.dart';
import 'package:icex_atlas/features/orientador/application/post_search_controller.dart';
import 'package:icex_atlas/features/orientador/domain/post_search.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/app_shell.dart';
import 'package:icex_atlas/shared/widgets/brand.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Orientador sin IA (D-049): se escribe qué se necesita, recomienda publicaciones del feed y
/// propone cómo afinar. Cada mensaje y cada filtro se ve como una etiqueta que se puede quitar.
class PostSearchPage extends ConsumerStatefulWidget {
  const PostSearchPage({super.key});

  @override
  ConsumerState<PostSearchPage> createState() => _PostSearchPageState();
}

class _PostSearchPageState extends ConsumerState<PostSearchPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send([String? example]) {
    final v = example ?? _text.text;
    if (v.trim().isEmpty) return;
    _text.clear();
    FocusScope.of(context).unfocus();
    unawaited(ref.read(postSearchControllerProvider.notifier).say(v));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final s = ref.watch(postSearchControllerProvider);
    final c = ref.read(postSearchControllerProvider.notifier);
    final results = s.results;
    listenScrollToTop(ref, AppTab.orientador, _scroll);

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) unawaited(c.loadMore());
        return false;
      },
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          HeroHeader(title: l.orientadorTitle, subtitle: l.searchIntro),
          if (ref.watch(appEnvProvider).showDemoBanner) const DemoBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: IcexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('search-input'),
                          controller: _text,
                          maxLength: 200,
                          buildCounter: (
                            _, {
                            required currentLength,
                            required isFocused,
                            maxLength,
                          }) => null,
                          textInputAction: TextInputAction.search,
                          textCapitalization: TextCapitalization.sentences,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: s.search.isEmpty ? l.searchHint : l.searchHintRefine,
                            isDense: true,
                            fillColor: IcexColors.muted,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            border: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(24)),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        key: const Key('search-send'),
                        tooltip: l.searchSend,
                        onPressed: _send,
                        icon: const Icon(Icons.search_rounded),
                      ),
                    ],
                  ),
                  if (s.notUnderstood)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(l.searchNotUnderstood, style: t.bodyMedium),
                    ),
                  if (s.search.isEmpty) ...[
                    const SizedBox(height: 16),
                    Text(l.searchExamples, style: t.titleSmall),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final e in [
                          l.searchExample1,
                          l.searchExample2,
                          l.searchExample3,
                          l.searchExample4,
                        ])
                          ActionChip(label: Text(e), onPressed: () => _send(e)),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    _Criteria(search: s.search, onChanged: c.apply, onRestart: c.restart),
                  ],
                ],
              ),
            ),
          ),
          if (s.loading)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (s.error != null)
            ErrorView(error: s.error!, onRetry: c.retry)
          else if (results != null && results.page.items.isEmpty && !s.loading)
            EmptyState(message: l.searchEmpty, icon: Icons.search_off_rounded)
          else if (results != null && results.page.items.isNotEmpty) ...[
            _Answer(search: s.search, results: results, onChanged: c.apply),
            for (final p in results.page.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ConnectedPostCard(key: ValueKey('search-${p.id}'), post: p, flat: true),
              ),
            if (results.page.hasMore)
              const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
          ],
        ],
      ),
    );
  }
}

String _typeLabel(AppLocalizations l, PostTipo t) => switch (t) {
  PostTipo.general => l.searchTypeGeneral,
  PostTipo.evento => l.searchTypeEvent,
  PostTipo.oportunidadLaboral => l.searchTypeJob,
  PostTipo.logro => l.searchTypeAchievement,
  PostTipo.novedadOficial => l.searchTypeNews,
};

String _daysLabel(AppLocalizations l, int days) => switch (days) {
  1 => l.searchLastDay,
  7 => l.searchLastWeek,
  30 => l.searchLastMonth,
  _ => l.searchLastYear,
};

/// Lo que se está buscando ahora mismo: cada etiqueta se quita con su X.
class _Criteria extends StatelessWidget {
  const _Criteria({required this.search, required this.onChanged, required this.onRestart});

  final PostSearch search;
  final ValueChanged<PostSearch> onChanged;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget chip(String label, PostSearch without) => InputChip(
      label: Text(label),
      deleteButtonTooltipMessage: l.searchRemove(label),
      onDeleted: () => onChanged(without),
    );
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final x in search.textos)
          chip(
            x,
            search.copyWith(
              textos: [
                for (final y in search.textos)
                  if (y != x) y,
              ],
            ),
          ),
        if (search.tipo case final x?) chip(_typeLabel(l, x), search.copyWith(tipo: () => null)),
        if (search.pais case final x?) chip(x, search.copyWith(pais: () => null)),
        if (search.sector case final x?) chip(x, search.copyWith(sector: () => null)),
        if (search.dias case final x?) chip(_daysLabel(l, x), search.copyWith(dias: () => null)),
        TextButton(
          key: const Key('search-restart'),
          onPressed: onRestart,
          child: Text(l.searchRestart),
        ),
      ],
    );
  }
}

/// «He encontrado 12 publicaciones. ¿Afinamos?» y los filtros que de verdad reducen la lista.
class _Answer extends StatelessWidget {
  const _Answer({required this.search, required this.results, required this.onChanged});

  final PostSearch search;
  final PostSearchResults results;
  final ValueChanged<PostSearch> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final total = results.page.total ?? results.page.items.length;
    Iterable<PostFacet> useful(List<PostFacet> facets, int max) =>
        facets.where((f) => f.n < total).take(max);
    final options = <(String, PostSearch)>[
      if (search.tipo == null)
        for (final f in useful(results.tipos, 5))
          (
            l.searchFacet(_typeLabel(l, PostTipo.parse(f.valor)), f.n),
            search.copyWith(tipo: () => PostTipo.parse(f.valor)),
          ),
      if (search.pais == null)
        for (final f in useful(results.paises, 4))
          (l.searchFacet(f.valor, f.n), search.copyWith(pais: () => f.valor)),
      if (search.sector == null)
        for (final f in useful(results.sectores, 4))
          (l.searchFacet(f.valor, f.n), search.copyWith(sector: () => f.valor)),
      if (search.dias == null && total > 1) (_daysLabel(l, 30), search.copyWith(dias: () => 30)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Semantics(
            liveRegion: true,
            child: Text(
              options.isEmpty ? l.searchFound(total) : '${l.searchFound(total)} ${l.searchRefine}',
              key: const Key('search-answer'),
              style: t.titleMedium,
            ),
          ),
        ),
        if (options.isNotEmpty)
          SingleChildScrollView(
            key: const Key('search-refine'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (label, next) in options)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(label: Text(label), onPressed: () => onChanged(next)),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
