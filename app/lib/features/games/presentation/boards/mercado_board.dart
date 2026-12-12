import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/mercado.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

class MercadoBoardView extends StatefulWidget {
  const MercadoBoardView({
    required this.game,
    required this.session,
    this.saved,
    this.readOnly = false,
    super.key,
  });

  final DailyGame game;
  final GameSession session;
  final Map<String, dynamic>? saved;
  final bool readOnly;

  @override
  State<MercadoBoardView> createState() => _MercadoBoardViewState();
}

class _MercadoBoardViewState extends State<MercadoBoardView> {
  late MercadoGame _g = () {
    final g = MercadoGame.fromJson(widget.game.id, widget.game.contenido);
    return widget.saved == null ? g : g.restore(widget.saved!);
  }();
  final _input = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _try(String value) {
    final l = AppLocalizations.of(context);
    final v = value.trim();
    if (v.isEmpty || widget.readOnly || _g.finished) return;
    if (_g.alreadyTried(v)) {
      setState(() => _error = l.mercadoAlready);
      return;
    }
    final known = _g.opciones.any((o) => o.toLowerCase() == v.toLowerCase());
    if (!known && _g.suggestions(v).isEmpty) {
      setState(() => _error = l.mercadoUnknown);
      return;
    }
    final pick = known ? v : _g.suggestions(v).first;
    final next = _g.guess(pick);
    unawaited(next.solved ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact());
    setState(() {
      _g = next;
      _error = null;
      _input.clear();
    });
    widget.session.save(next.toJson());
    if (next.finished) {
      _focus.unfocus();
      unawaited(
        widget.session.finish(
          GameSubmission(
            puzzleId: widget.game.id,
            kind: GameKind.mercado,
            answer: {'intentos': next.guesses},
            elapsed: widget.session.elapsed,
            hints: next.hintsUsed,
            completed: next.solved,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final answer = widget.game.solucion?['nombre'] as String?;
    final suggestions = _g.suggestions(_input.text);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (var i = 0; i < _g.pistas.length; i++)
          _HintCard(
            index: i,
            text: _g.pistas[i],
            visible: i < _g.revealed || widget.readOnly,
            wrongGuess: i < _g.guesses.length && !(i == _g.guesses.length - 1 && _g.solved)
                ? _g.guesses[i]
                : null,
          ),
        const SizedBox(height: 12),
        if (_g.finished || widget.readOnly)
          _ResultCard(solved: _g.solved, answer: answer ?? (_g.solved ? _g.guesses.last : null))
        else ...[
          Text(l.mercadoTriesLeft(_g.maxIntentos - _g.guesses.length), style: t.bodySmall),
          const SizedBox(height: 8),
          TextField(
            controller: _input,
            focusNode: _focus,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.words,
            autocorrect: false,
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: _try,
            decoration: InputDecoration(
              hintText: l.mercadoGuessHint,
              errorText: _error,
              prefixIcon: const Icon(Icons.public_rounded),
              suffixIcon: IconButton(
                tooltip: l.mercadoTry,
                icon: const Icon(Icons.send_rounded, color: IcexColors.primary),
                onPressed: () => _try(_input.text),
              ),
            ),
          ),
          if (suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions) ActionChip(label: Text(s), onPressed: () => _try(s)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({
    required this.index,
    required this.text,
    required this.visible,
    this.wrongGuess,
  });

  final int index;
  final String text;
  final bool visible;
  final String? wrongGuess;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: visible ? IcexColors.card : IcexColors.muted,
          borderRadius: BorderRadius.circular(IcexTheme.radius),
          border: Border.all(color: visible ? IcexColors.border : Colors.transparent),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: visible ? const Color(0xFF0F6B5C) : IcexColors.border,
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  color: visible ? Colors.white : IcexColors.mutedForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.mercadoHint(index + 1), style: t.bodySmall),
                  const SizedBox(height: 2),
                  Text(visible ? text : '· · ·', style: t.bodyLarge),
                  if (wrongGuess != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.close_rounded, size: 16, color: IcexColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          wrongGuess!,
                          style: t.bodySmall?.copyWith(
                            color: IcexColors.primary,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.solved, this.answer});

  final bool solved;
  final String? answer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: solved
              ? const [Color(0xFF0F6B5C), Color(0xFF0B4F44)]
              : const [IcexColors.phase0, Color(0xFF5E554F)],
        ),
        borderRadius: BorderRadius.circular(IcexTheme.radius),
      ),
      child: Row(
        children: [
          Icon(solved ? Icons.verified_rounded : Icons.flag_rounded, color: Colors.white, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  solved ? l.gamesSolvedTitle : l.gamesFailedTitle,
                  style: t.titleMedium?.copyWith(color: Colors.white),
                ),
                if (answer != null)
                  Text(l.mercadoAnswer(answer!), style: t.bodyLarge?.copyWith(color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
