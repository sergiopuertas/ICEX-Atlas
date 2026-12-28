import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/map/application/club_lists.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/paged_list.dart';

/// Lista de clubes: los míos arriba, el resto debajo, con búsqueda y «Crear club».
class ClubsPage extends ConsumerStatefulWidget {
  const ClubsPage({super.key});

  @override
  ConsumerState<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends ConsumerState<ClubsPage> {
  final _search = Debouncer(const Duration(milliseconds: 300));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _loadMore() => ref.read(clubsListProvider.notifier).loadMore().ignore();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final clubs = ref.watch(clubsListProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.clubsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('clubs-create'),
        onPressed: () => context.push(Routes.clubNew),
        icon: const Icon(Icons.add),
        label: Text(l.clubCreate),
      ),
      body: switch (clubs) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(clubsListProvider.future),
          child: LoadMoreOnScroll(
            onLoadMore: _loadMore,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(l.clubsSubtitle, style: t.bodyMedium),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('clubs-search'),
                  onChanged: (v) =>
                      _search(() => ref.read(clubsListProvider.notifier).search(v).ignore()),
                  decoration: InputDecoration(
                    hintText: l.clubsSearch,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 16),
                ..._sections(l, t, value.items),
                if (value.hasMore) LoadMoreFooter(onLoadMore: _loadMore),
              ],
            ),
          ),
        ),
        AsyncValue(:final error?) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(clubsListProvider),
        ),
        _ => const LoadingView(),
      },
    );
  }

  List<Widget> _sections(AppLocalizations l, TextTheme t, List<Club> shown) {
    if (shown.isEmpty) {
      final searching = ref.read(clubsListProvider.notifier).searching;
      return [Text(searching ? l.clubsNoResults : l.clubsEmpty, style: t.bodyLarge)];
    }
    final mine = shown.where((c) => c.isMember).toList();
    final others = shown.where((c) => !c.isMember).toList();
    return [
      if (mine.isNotEmpty) ...[
        Text(l.clubsMine, style: t.titleMedium),
        const SizedBox(height: 8),
        for (final c in mine) ClubTile(club: c),
        const SizedBox(height: 16),
      ],
      if (others.isNotEmpty) ...[
        Text(l.clubsAll, style: t.titleMedium),
        const SizedBox(height: 8),
        for (final c in others) ClubTile(club: c),
      ],
    ];
  }
}

class ClubTile extends StatelessWidget {
  const ClubTile({required this.club, super.key});

  final Club club;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final c = club;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IcexCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          onTap: () => context.push(Routes.club(c.id)),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: IcexColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.groups_rounded, color: IcexColors.primary),
          ),
          title: Text(c.nombre, style: t.titleSmall),
          subtitle: Text(
            '${c.ciudad}, ${c.pais} · ${l.clubMembers(c.miembrosCount)}',
            style: t.bodySmall,
          ),
          trailing: c.isAdmin && (c.solicitudesCount ?? 0) > 0
              ? Badge.count(count: c.solicitudesCount!, child: const Icon(Icons.chevron_right))
              : const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
