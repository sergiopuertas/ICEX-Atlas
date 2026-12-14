import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/presentation/compose_page.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:share_plus/share_plus.dart';

/// Hoja de fin de partida: resultado, puesto en tu red y acciones sociales (compartir en
/// el feed, enviar fuera de la app y retar a alguien).
Future<void> showCompletionSheet(
  BuildContext context, {
  required GameKind kind,
  required SubmitOutcome outcome,
  required GameSubmission submission,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _CompletionSheet(kind: kind, outcome: outcome, submission: submission),
);

class _CompletionSheet extends ConsumerWidget {
  const _CompletionSheet({required this.kind, required this.outcome, required this.submission});

  final GameKind kind;
  final SubmitOutcome outcome;
  final GameSubmission submission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final games = ref.watch(gamesControllerProvider).value;
    final game = games?.byKind(kind);
    final racha = games?.racha ?? outcome.racha;
    final result =
        game?.myResult ??
        GameResult(
          completado: outcome.completado,
          tiempoMs: submission.elapsed.inMilliseconds,
          puntuacion: outcome.puntuacion,
          movimientos: submission.moves,
          pistas: submission.hints,
          puntos: submission.points,
        );
    final text = shareText(
      title: kind.title(l),
      numero: game?.numero ?? 0,
      result: result,
      kind: kind,
      racha: racha,
    );
    final title = switch (kind) {
      GameKind.serpiente => l.gamesGameOver,
      _ when !outcome.completado => l.gamesFailedTitle,
      _ => l.gamesSolvedTitle,
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: GameIcon(kind: kind, size: 64, done: outcome.completado),
            ),
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Text(title, style: t.headlineSmall)),
            if (racha > 1) ...[
              const SizedBox(height: 4),
              Text('🔥 ${l.gamesStreak(racha)}', style: t.bodyMedium),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (kind.timed)
                  _Stat(label: l.gamesTime, value: formatDuration(submission.elapsed)),
                if (kind == GameKind.serpiente)
                  _Stat(label: l.gameSerpiente, value: l.snakeScore(submission.points ?? 0)),
                _Stat(label: l.gamesScore, value: '${outcome.puntuacion}'),
                if (outcome.posicion != null && (outcome.participantes ?? 0) > 1)
                  _Stat(
                    label: l.gamesPosition,
                    value: l.gamesPositionValue(outcome.posicion!, outcome.participantes!),
                  ),
              ],
            ),
            if (outcome.pending) ...[
              const SizedBox(height: 12),
              Text(l.gamesSavedOffline, style: t.bodySmall, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  unawaited(context.push(Routes.compose, extra: ComposeArgs(text: text)));
                },
                icon: const Icon(Icons.dynamic_feed_rounded),
                label: Text(l.gamesShareFeed),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: game == null || outcome.pending
                        ? null
                        : () async {
                            Navigator.pop(context);
                            await showChallengeSheet(context, game);
                          },
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: Text(l.gamesChallenge),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(ShareParams(text: text)),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: Text(l.gamesShareOut),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                unawaited(context.push(Routes.gamesRanking));
              },
              child: Text(l.gamesRankingSeeAll),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: IcexColors.secondary,
          borderRadius: BorderRadius.circular(IcexTheme.radius),
        ),
        child: Column(
          children: [
            Text(value, style: t.titleLarge, maxLines: 1),
            const SizedBox(height: 2),
            Text(label, style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Elegir a quién retar entre las personas que sigues.
Future<void> showChallengeSheet(BuildContext context, DailyGame game) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _ChallengeSheet(game: game),
);

final FutureProvider<List<ProfileCard>> _followingProvider =
    FutureProvider.autoDispose<List<ProfileCard>>((ref) async {
      final me = ref.watch(sessionUserIdProvider);
      if (me == null) return const [];
      final page = await ref.read(profilesRepositoryProvider).listFollows(me, following: true);
      return page.items;
    });

class _ChallengeSheet extends ConsumerStatefulWidget {
  const _ChallengeSheet({required this.game});

  final DailyGame game;

  @override
  ConsumerState<_ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends ConsumerState<_ChallengeSheet> {
  final _picked = <String>{};
  bool _busy = false;

  Future<void> _send() async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final n = await ref
          .read(gamesControllerProvider.notifier)
          .challenge(widget.game.id, _picked.toList());
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, l.gamesChallengeSent(n));
    } on Object catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, ErrorView.messageFor(l, e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final people = ref.watch(_followingProvider);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.gamesChallengeTitle, style: t.titleLarge),
                const SizedBox(height: 4),
                Text(l.gamesChallengeHint, style: t.bodySmall),
              ],
            ),
          ),
          Expanded(
            child: switch (people) {
              AsyncValue(:final value?) when value.isEmpty => EmptyState(
                message: l.gamesChallengeEmpty,
                icon: Icons.group_outlined,
              ),
              AsyncValue(:final value?) => ListView.builder(
                controller: scroll,
                itemCount: value.length,
                itemBuilder: (_, i) {
                  final p = value[i];
                  return CheckboxListTile(
                    value: _picked.contains(p.userId),
                    onChanged: (v) => setState(() {
                      if (v ?? false) {
                        if (_picked.length < 10) _picked.add(p.userId);
                      } else {
                        _picked.remove(p.userId);
                      }
                    }),
                    secondary: Avatar.of(p, size: 40),
                    title: Text(p.nombre),
                    subtitle: Text(p.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                },
              ),
              AsyncValue(:final error?) => ErrorView(error: error),
              _ => const LoadingView(),
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _picked.isEmpty || _busy ? null : _send,
                child: Text(l.gamesChallengeSend(_picked.length)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
