import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/domain/mentions.dart';
import 'package:icex_atlas/shared/widgets/expandable_text.dart';

/// Texto de una publicación con las menciones (`@Ana`, `@Club Lima`) resaltadas: tocar una
/// abre el perfil o el club. Sin menciones es un [Text] normal (o [ExpandableText]).
class MentionText extends StatefulWidget {
  const MentionText(
    this.text, {
    this.style,
    this.expandable = false,
    this.trimLines = 6,
    this.maxLines,
    this.overflow,
    super.key,
  });

  final String text;
  final TextStyle? style;

  /// Recorta a [trimLines] con «Leer más» (feed).
  final bool expandable;
  final int trimLines;

  /// Para vistas previas cortas (no expandibles).
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  State<MentionText> createState() => _MentionTextState();
}

class _MentionTextState extends State<MentionText> {
  final _recognizers = <TapGestureRecognizer>[];
  List<TextPiece>? _pieces;
  String? _parsedFor;

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  List<TextPiece>? get _mentions {
    if (_parsedFor != widget.text) {
      _parsedFor = widget.text;
      _pieces = hasMentions(widget.text) ? parseMentions(widget.text) : null;
    }
    return _pieces;
  }

  void _open(Mention m) {
    final route = switch (m.kind) {
      MentionKind.socio => Routes.profileById(m.id),
      MentionKind.club => Routes.club(m.id),
    };
    context.push<void>(route).ignore();
  }

  InlineSpan _span(List<TextPiece> pieces) {
    _disposeRecognizers();
    return TextSpan(
      children: [
        for (final p in pieces)
          switch (p) {
            PlainPiece(:final text) => TextSpan(text: text),
            MentionPiece(:final mention) => TextSpan(
              text: mention.display,
              style: const TextStyle(color: IcexColors.primary, fontWeight: FontWeight.w600),
              semanticsLabel: mention.nombre,
              recognizer: (TapGestureRecognizer()..onTap = () => _open(mention)).also(
                _recognizers.add,
              ),
            ),
          },
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pieces = _mentions;
    final span = pieces == null ? null : _span(pieces);
    if (widget.expandable) {
      return ExpandableText(
        widget.text,
        style: widget.style,
        trimLines: widget.trimLines,
        span: span,
      );
    }
    if (span == null) {
      return Text(
        widget.text,
        style: widget.style,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
      );
    }
    return Text.rich(
      span,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );
  }
}

extension<T> on T {
  T also(void Function(T) f) {
    f(this);
    return this;
  }
}
