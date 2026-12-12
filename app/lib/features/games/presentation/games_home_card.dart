import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Tira compacta en Inicio con los pasatiempos del día. Ocupa una fila, no interrumpe el
/// feed y se puede ocultar (ajuste `mostrar_en_inicio`). Si no hay datos, no ocupa nada.
class GamesHomeCard extends ConsumerWidget {
  const GamesHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(gamesControllerProvider).value;
    if (data == null || !data.settings.showOnHome || data.games.isEmpty) {
      return const SizedBox(height: 8);
    }
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final allDone = data.completed == data.games.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: IcexCard(
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.push(Routes.games),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.gamesHomeTitle, style: t.titleSmall),
                          Text(
                            [
                              if (data.racha > 0) '🔥 ${l.gamesStreak(data.racha)}',
                              if (allDone)
                                l.gamesComeBack
                              else
                                l.gamesProgress(data.completed, data.games.length),
                            ].join(' · '),
                            style: t.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<void>(
                  icon: const Icon(Icons.more_horiz_rounded, color: IcexColors.mutedForeground),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: () {
                        showSnack(context, l.gamesHomeHidden);
                        unawaited(
                          ref
                              .read(gamesControllerProvider.notifier)
                              .updateSettings(data.settings.copyWith(showOnHome: false))
                              .then<void>(
                                (_) {},
                                onError: (Object e) {
                                  if (context.mounted) {
                                    showSnack(context, ErrorView.messageFor(l, e));
                                  }
                                },
                              ),
                        );
                      },
                      child: Text(l.gamesHomeHide),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 74,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 12),
                children: [
                  for (final g in data.games)
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Semantics(
                        button: true,
                        label: g.kind.title(l),
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => context.push(Routes.game(g.kind)),
                          child: SizedBox(
                            width: 64,
                            child: Column(
                              children: [
                                Hero(
                                  tag: 'game-icon-${g.kind.code}',
                                  child: GameIcon(kind: g.kind, done: g.played),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  g.kind.title(l),
                                  style: t.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
