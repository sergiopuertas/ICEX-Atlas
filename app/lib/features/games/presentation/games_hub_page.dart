import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/features/games/presentation/leaderboard_page.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Portada de Pasatiempos: racha, retos recibidos, los juegos del día con lo que ha hecho tu
/// red, misiones (discretas, se pueden ocultar) y un adelanto del ranking.
class GamesHubPage extends ConsumerWidget {
  const GamesHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final state = ref.watch(gamesControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.gamesTitle),
        actions: [
          IconButton(
            tooltip: l.gamesRanking,
            icon: const Icon(Icons.leaderboard_outlined),
            onPressed: () => context.push(Routes.gamesRanking),
          ),
          IconButton(
            tooltip: l.gamesSettings,
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => showGamesSettingsSheet(context),
          ),
        ],
      ),
      body: switch (state) {
        AsyncValue(:final value?) => RefreshIndicator(
          color: IcexColors.primary,
          onRefresh: () {
            ref.invalidate(gamesLeaderboardProvider);
            return ref.read(gamesControllerProvider.notifier).refresh();
          },
          child: _HubBody(data: value),
        ),
        AsyncValue(:final error?) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(gamesControllerProvider),
        ),
        _ => const LoadingView(),
      },
    );
  }
}

class _HubBody extends StatelessWidget {
  const _HubBody({required this.data});

  final DailyGames data;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final challenges = data.pendingChallenges;
    final missions = data.settings.showMissions ? data.missions : const <Mission>[];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _StreakHeader(data: data),
        if (data.offline)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, size: 18, color: IcexColors.mutedForeground),
                const SizedBox(width: 8),
                Expanded(child: Text(l.gamesOffline, style: t.bodySmall)),
              ],
            ),
          ),
        for (final c in challenges.take(3))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _ChallengeBanner(challenge: c, data: data),
          ),
        const SizedBox(height: 8),
        for (final g in data.games)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: GameTile(game: g),
          ),
        if (missions.isNotEmpty) ...[
          _SectionTitle(title: l.gamesMissions, subtitle: l.gamesMissionsHint),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: IcexCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [for (final m in missions) _MissionRow(mission: m)]),
            ),
          ),
        ],
        _SectionTitle(
          title: l.gamesRanking,
          subtitle: l.gamesRankingSubtitle,
          action: TextButton(
            onPressed: () => context.push(Routes.gamesRanking),
            child: Text(l.gamesRankingSeeAll),
          ),
        ),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LeaderboardPreview()),
      ],
    );
  }
}

class _StreakHeader extends StatelessWidget {
  const _StreakHeader({required this.data});

  final DailyGames data;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final total = data.games.length;
    final done = data.completed;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(IcexTheme.radius + 4),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC50516), Color(0xFF8E0410)],
        ),
      ),
      child: Row(
        children: [
          _FlameBadge(days: data.racha),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.racha > 0 ? l.gamesStreak(data.racha) : l.gamesStreakNone,
                  style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  data.rachaMax > 0
                      ? '${l.gamesProgress(done, total)} · ${l.gamesBestStreak(data.rachaMax)}'
                      : l.gamesProgress(done, total),
                  style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : done / total),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      color: IcexColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlameBadge extends StatelessWidget {
  const _FlameBadge({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            color: days > 0 ? IcexColors.accent : Colors.white70,
            size: 26,
          ),
          Text(
            '$days',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, height: 1),
          ),
        ],
      ),
    ),
  );
}

class _ChallengeBanner extends StatelessWidget {
  const _ChallengeBanner({required this.challenge, required this.data});

  final ChallengeFrom challenge;
  final DailyGames data;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final game = data.games.firstWhere(
      (g) => g.challenges.any((c) => c.id == challenge.id),
      orElse: () => data.games.first,
    );
    return Material(
      color: IcexColors.promoTag,
      borderRadius: BorderRadius.circular(IcexTheme.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(IcexTheme.radius),
        onTap: () => context.push(Routes.game(game.kind)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Avatar.of(challenge.from, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l.gamesChallengedBy(challenge.from.nombre, game.kind.title(l)),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de un juego del día. Se usa en la portada y (compacta) en Inicio.
class GameTile extends StatelessWidget {
  const GameTile({required this.game, super.key});

  final DailyGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final r = game.myResult;
    final kind = game.kind;
    final status = switch (r) {
      null => null,
      GameResult(pending: true) => l.gamesPendingSend,
      GameResult(completado: false) => l.gamesFailedTitle,
      _ when kind.timed => formatDuration(r.tiempo),
      _ => l.gamesPoints(r.puntos ?? r.puntuacion),
    };
    return IcexCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push(Routes.game(kind)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Hero(
                tag: 'game-icon-${kind.code}',
                child: GameIcon(kind: kind, done: game.played),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(kind.title(l), style: t.titleSmall),
                        Text(
                          l.gamesNumber(game.numero),
                          style: t.bodySmall?.copyWith(color: IcexColors.mutedForeground),
                        ),
                        if (game.tematica) _ThemeBadge(label: l.gamesThemeBadge),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      kind.tagline(l),
                      style: t.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    _SocialProof(game: game),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (status != null && !kind.replayable)
                Text(status, style: t.labelLarge?.copyWith(color: IcexColors.mutedForeground))
              else
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () => context.push(Routes.game(kind)),
                  child: Text(game.played ? l.gamesPlayAgain : l.gamesPlay),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeBadge extends StatelessWidget {
  const _ThemeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(color: IcexColors.promoTag, borderRadius: BorderRadius.circular(6)),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: IcexColors.onAccent),
    ),
  );
}

class _SocialProof extends StatelessWidget {
  const _SocialProof({required this.game});

  final DailyGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme.bodySmall?.copyWith(color: IcexColors.mutedForeground);
    if (game.followedPlayed == 0) return Text(l.gamesBeFirst, style: t);
    final sample = game.followedSample.take(3).toList();
    return Row(
      children: [
        if (sample.isNotEmpty) ...[AvatarStack(people: sample), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            l.gamesFollowedPlayed(game.followedPlayed),
            style: t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Avatares superpuestos (hasta tres).
class AvatarStack extends StatelessWidget {
  const AvatarStack({required this.people, this.size = 20, super.key});

  final List<ProfileCard> people;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: size,
      width: size + (people.length - 1) * size * 0.65,
      child: Stack(
        children: [
          for (var i = 0; i < people.length; i++)
            Positioned(
              left: i * size * 0.65,
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: Avatar.of(people[i], size: size - 2),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle, this.action});

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: t.titleSmall)),
                if (subtitle != null) Text(subtitle!, style: t.bodySmall),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow({required this.mission});

  final Mission mission;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final m = mission;
    return Semantics(
      label:
          '${m.titulo}. ${m.descripcion}. '
          '${m.completada ? l.gamesMissionDone : '${m.progreso}/${m.objetivo}'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              missionIcon(m.icono),
              size: 22,
              color: m.completada ? const Color(0xFF1E7B3C) : IcexColors.mutedForeground,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.titulo, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(m.descripcion, style: t.bodySmall),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: m.ratio,
                      minHeight: 4,
                      backgroundColor: IcexColors.muted,
                      color: m.completada ? const Color(0xFF1E7B3C) : IcexColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              m.completada ? '✓' : '${m.progreso}/${m.objetivo}',
              style: t.labelLarge?.copyWith(color: IcexColors.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

IconData missionIcon(String code) => switch (code) {
  'person_add' => Icons.person_add_alt_1_rounded,
  'chat' => Icons.mode_comment_outlined,
  'thumb_up' => Icons.thumb_up_alt_outlined,
  'edit' => Icons.edit_outlined,
  'event' => Icons.event_outlined,
  'forum' => Icons.forum_outlined,
  'extension' => Icons.extension_outlined,
  'emoji_events' => Icons.emoji_events_outlined,
  'local_fire_department' => Icons.local_fire_department_outlined,
  _ => Icons.flag_outlined,
};

/// Ajustes de pasatiempos (se abren desde la portada y desde Ajustes).
Future<void> showGamesSettingsSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (_) => const _GamesSettingsSheet(),
);

class _GamesSettingsSheet extends ConsumerWidget {
  const _GamesSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final data = ref.watch(gamesControllerProvider).value;
    final s = data?.settings ?? const GameSettings();
    // Si falla, el controlador deshace el cambio (el interruptor vuelve solo) y se avisa.
    void save(GameSettings next) => unawaited(
      ref
          .read(gamesControllerProvider.notifier)
          .updateSettings(next)
          .then<void>(
            (_) {},
            onError: (Object e) {
              if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
            },
          ),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(l.gamesSettings, style: Theme.of(context).textTheme.titleMedium)),
          SwitchListTile(
            title: Text(l.gamesShowOnHome),
            value: s.showOnHome,
            onChanged: data == null ? null : (v) => save(s.copyWith(showOnHome: v)),
          ),
          SwitchListTile(
            title: Text(l.gamesShowMissions),
            value: s.showMissions,
            onChanged: data == null ? null : (v) => save(s.copyWith(showMissions: v)),
          ),
          SwitchListTile(
            title: Text(l.gamesShowInRanking),
            subtitle: Text(l.gamesShowInRankingHelp),
            value: s.showInRanking,
            onChanged: data == null ? null : (v) => save(s.copyWith(showInRanking: v)),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
