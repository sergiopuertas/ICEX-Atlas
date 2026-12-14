import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/memory.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/brand.dart';

class MemoryBoardView extends StatefulWidget {
  const MemoryBoardView({required this.game, required this.session, this.saved, super.key});

  final DailyGame game;
  final GameSession session;
  final Map<String, dynamic>? saved;

  @override
  State<MemoryBoardView> createState() => _MemoryBoardViewState();
}

class _MemoryBoardViewState extends State<MemoryBoardView> {
  late MemoryGame _g = _fresh(restore: true);
  Timer? _hide;

  MemoryGame _fresh({bool restore = false}) {
    final g = MemoryGame.fromJson(widget.game.contenido);
    return restore && widget.saved != null ? g.restore(widget.saved!) : g;
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _flip(int i) {
    if (_g.isSolved) return;
    _hide?.cancel();
    final next = _g.flip(i);
    if (identical(next, _g)) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _g = next);
    widget.session.save(next.toJson());
    if (next.showingMismatch) {
      _hide = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _g = _g.hideMismatch());
      });
    }
    if (next.isSolved) {
      unawaited(
        widget.session.finish(
          GameSubmission(
            puzzleId: widget.game.id,
            kind: GameKind.memoria,
            answer: const {},
            elapsed: widget.session.elapsed,
            moves: next.moves,
          ),
        ),
      );
    }
  }

  void _again() {
    setState(() => _g = _fresh());
    widget.session.restart();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final found = _g.matched.length ~/ 2;
    return LayoutBuilder(
      builder: (context, box) {
        const cols = 4;
        final rows = (_g.cards.length / cols).ceil();
        final w = (box.maxWidth - 32 - (cols - 1) * 8) / cols;
        final h = math.min(w * 1.25, (box.maxHeight - 120 - (rows - 1) * 8) / rows);
        return Column(
          children: [
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(l.memoryPairs(found, _g.pairs), style: t.titleSmall),
                const SizedBox(width: 16),
                Text(l.memoryMoves(_g.moves), style: t.bodySmall),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _g.cards.length; i++)
                      SizedBox(
                        width: w,
                        height: h,
                        child: _FlipCard(
                          card: _g.cards[i],
                          index: i,
                          faceUp: _g.isVisible(i),
                          matched: _g.matched.contains(i),
                          onTap: () => _flip(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_g.isSolved)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: FilledButton.icon(
                  onPressed: _again,
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(l.gamesPlayAgain),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Carta con giro 3D (respeta «reducir movimiento» del sistema).
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.card,
    required this.index,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  final MemoryCard card;
  final int index;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: !faceUp,
      label: faceUp ? '${card.flag ?? ''} ${card.label}' : l.memoryCardHidden(index + 1),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: faceUp ? 1 : 0),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) {
            final showFront = v >= 0.5;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(math.pi * v),
              child: showFront
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(math.pi),
                      child: _front(context),
                    )
                  : _back(),
            );
          },
        ),
      ),
    );
  }

  Widget _back() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: icexHeroGradient,
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 3))],
    ),
    child: Center(
      child: Icon(Icons.public_rounded, color: Colors.white.withValues(alpha: 0.85), size: 28),
    ),
  );

  Widget _front(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: matched ? const Color(0xFFE6F4EA) : IcexColors.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: matched ? const Color(0xFF1E7B3C) : IcexColors.border,
        width: matched ? 2 : 1,
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (card.flag != null) Text(card.flag!, style: const TextStyle(fontSize: 26)),
        if (!card.isCountry)
          const Icon(Icons.location_city_rounded, size: 20, color: IcexColors.mutedForeground),
        const SizedBox(height: 4),
        Text(
          card.label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: IcexColors.foreground, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
