import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Emojis que se ven bien en cualquier móvil.
///
/// La app usa DM Sans, que trae dibujo propio para algunos caracteres que también son emoji
/// (cifras, ©, ™, flechas, ✔, ☺, ♥...). Flutter usa entonces la letra de DM Sans y descarta el
/// resto de la secuencia, y emojis como 1️⃣, ❤️, ☺️ o ↩️ salían como un símbolo suelto o un
/// cuadrado. Aquí cada emoji se pinta con la fuente de emojis del sistema.

/// Fuente de emojis del sistema, en orden de preferencia.
List<String> get emojiFontFamilies => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => const ['Apple Color Emoji'],
  TargetPlatform.windows => const ['Segoe UI Emoji'],
  _ => const ['Noto Color Emoji'],
};

// El lint no conoce estas propiedades Unicode, pero el motor de Dart sí (probado en los tests).
// ignore: valid_regexps
final _emojiPresentation = RegExp(r'\p{Emoji_Presentation}', unicode: true);

/// Si un carácter visible (grafema) es un emoji: los que lo son por defecto (😀, banderas,
/// familias...), las teclas (1️⃣) y cualquier carácter con el selector de emoji (U+FE0F).
bool isEmojiGrapheme(String g) =>
    g.contains('\u{FE0F}') || g.contains('\u{20E3}') || _emojiPresentation.hasMatch(g);

/// [text] con cada tramo de emojis en la fuente de emojis del sistema.
TextSpan emojiTextSpan(String text, {TextStyle? style}) {
  final children = <TextSpan>[];
  final buf = StringBuffer();
  bool? emojiRun;
  void flush() {
    if (buf.isEmpty) return;
    children.add(
      emojiRun!
          ? TextSpan(
              text: buf.toString(),
              style: TextStyle(
                fontFamily: emojiFontFamilies.first,
                fontFamilyFallback: emojiFontFamilies,
              ),
            )
          : TextSpan(text: buf.toString()),
    );
    buf.clear();
  }

  for (final g in text.characters) {
    final emoji = isEmojiGrapheme(g);
    if (emojiRun != null && emoji != emojiRun) flush();
    emojiRun = emoji;
    buf.write(g);
  }
  flush();
  if (children.length == 1 && children.single.style == null) {
    return TextSpan(text: text, style: style);
  }
  return TextSpan(style: style, children: children);
}

/// Como [Text], pero con los emojis siempre en color.
class EmojiText extends StatelessWidget {
  const EmojiText(this.text, {this.style, this.maxLines, this.overflow, super.key});

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => Text.rich(
    emojiTextSpan(text, style: style),
    maxLines: maxLines,
    overflow: overflow,
  );
}

/// Controlador de texto que también muestra bien los emojis mientras se escribe.
class EmojiTextEditingController extends TextEditingController {
  EmojiTextEditingController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    // Mientras el teclado compone (p. ej. predicción), se respeta el subrayado de Flutter.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    return emojiTextSpan(text, style: style);
  }
}
