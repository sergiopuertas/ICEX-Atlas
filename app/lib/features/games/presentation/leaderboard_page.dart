import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Ranking entre tú y las personas que sigues: hoy o esta semana, de todos los juegos o de
/// uno. Solo aparece quien lo tiene activado en sus ajustes.
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({this.initialKind, super.key});

  final GameKind? initialKind;

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  late GameKind? _kind = widget.initialKind;
  LeaderboardPeriod _period = LeaderboardPeriod.hoy;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.gamesRanking)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<LeaderboardPeriod>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: LeaderboardPeriod.hoy, label: Text(l.gamesRankingToday)),
                ButtonSegment(value: LeaderboardPeriod.semana, label: Text(l.gamesRankingWeek)),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              children: [
                _chip(l.gamesRankingAll, null),
                for (final k in GameKind.values) _chip(k.title(l), k),
              ],
            ),
          ),
          Expanded(
            child: LeaderboardList(kind: _kind, period: _period),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, GameKind? k) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: ChoiceChip(
      label: Text(label),
      selected: _kind == k,
      onSelected: (_) => setState(() => _kind = k),
    ),
  );
}

class LeaderboardList extends ConsumerWidget {
  const LeaderboardList({required this.kind, required this.period, super.key});

  final GameKind? kind;
  final LeaderboardPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final provider = gamesLeaderboardProvider(kind, period);
    return switch (ref.watch(provider)) {
      AsyncValue(:final value?) when value.length <= 1 && !value.any((e) => !e.yo) =>
        RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: LayoutBuilder(
            builder: (_, c) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: c.maxHeight,
                child: EmptyState(message: l.gamesRankingEmpty, icon: Icons.emoji_events_outlined),
              ),
            ),
          ),
        ),
      AsyncValue(:final value?) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: value.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, i) => LeaderboardRow(entry: value[i], kind: kind, period: period),
        ),
      ),
      AsyncValue(:final error?) => ErrorView(error: error, onRetry: () => ref.invalidate(provider)),
      _ => const LoadingView(),
    };
  }
}

/// Adelanto del ranking de hoy (los tres primeros y tu puesto) para la portada.
class LeaderboardPreview extends ConsumerWidget {
  const LeaderboardPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final entries = ref.watch(gamesLeaderboardProvider(null, LeaderboardPeriod.hoy));
    return switch (entries) {
      AsyncValue(:final value?) when !value.any((e) => !e.yo) => IcexCard(
        child: Text(l.gamesRankingEmpty, style: t.bodySmall),
      ),
      AsyncValue(:final value?) => Column(
        children: [
          for (final e in [...value.take(3), ...value.skip(3).where((e) => e.yo)])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: LeaderboardRow(entry: e, kind: null, period: LeaderboardPeriod.hoy),
            ),
        ],
      ),
      // Sin red el ranking no es imprescindible: no se muestra nada.
      AsyncValue(hasError: true) => const SizedBox.shrink(),
      _ => const SizedBox(height: 56, child: LoadingView()),
    };
  }
}

class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({required this.entry, required this.kind, required this.period, super.key});

  final LeaderboardEntry entry;
  final GameKind? kind;
  final LeaderboardPeriod period;

  static const _medals = [Color(0xFFD4A20B), Color(0xFF9AA3AD), Color(0xFFB46A3C)];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final e = entry;
    final name = e.yo ? l.gamesYou : e.perfil.nombre;
    // Un juego con reloj y un solo día: lo natural es comparar el tiempo.
    final detail = kind != null && kind!.timed && period == LeaderboardPeriod.hoy
        ? formatDuration(Duration(milliseconds: e.tiempoMs))
        : l.gamesPoints(e.puntuacion);
    return Material(
      color: e.yo ? IcexColors.promoTag : IcexColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(IcexTheme.radius),
        side: const BorderSide(color: IcexColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(IcexTheme.radius),
        onTap: e.yo ? null : () => context.push(Routes.profile(e.perfil.slug)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: e.posicion >= 1 && e.posicion <= 3
                    ? Icon(Icons.emoji_events_rounded, color: _medals[e.posicion - 1], size: 22)
                    : Text(
                        '${e.posicion}',
                        textAlign: TextAlign.center,
                        style: t.titleSmall?.copyWith(color: IcexColors.mutedForeground),
                      ),
              ),
              const SizedBox(width: 8),
              Avatar.of(e.perfil, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (e.racha > 1)
                      Text(
                        '🔥 ${l.gamesStreak(e.racha)}',
                        style: t.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Text(detail, style: t.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}
