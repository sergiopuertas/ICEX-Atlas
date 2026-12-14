import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/shared/widgets/emoji_text.dart';

void main() {
  test('reconoce emojis, banderas, teclas y corazones; no letras ni cifras sueltas', () {
    for (final e in ['😀', '❤️', '👍🏽', '🇪🇸', '1️⃣', '👨‍👩‍👧', '☺️', '↩️']) {
      expect(isEmojiGrapheme(e), isTrue, reason: e);
    }
    for (final t in ['a', '1', 'ñ', '©', '→', ' ']) {
      expect(isEmojiGrapheme(t), isFalse, reason: t);
    }
  });

  test('cada tramo de emojis va en la fuente de emojis; el texto conserva su estilo', () {
    const style = TextStyle(fontSize: 15);
    final span = emojiTextSpan('Hola 👋🏼 ¿qué tal? 1️⃣❤️', style: style);
    expect(span.style, style);
    final parts = span.children!.cast<TextSpan>();
    expect(parts.map((p) => p.text), ['Hola ', '👋🏼', ' ¿qué tal? ', '1️⃣❤️']);
    expect(parts[1].style?.fontFamily, emojiFontFamilies.first);
    expect(parts[0].style, isNull);
    expect(span.toPlainText(), 'Hola 👋🏼 ¿qué tal? 1️⃣❤️');
  });

  test('sin emojis queda un único tramo', () {
    final span = emojiTextSpan('Sin emojis');
    expect(span.children, isNull);
    expect(span.text, 'Sin emojis');
  });

  testWidgets('el campo de texto del chat muestra los emojis igual que la burbuja', (t) async {
    final c = EmojiTextEditingController(text: 'Vale 👍');
    addTearDown(c.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TextField(controller: c)),
      ),
    );
    final span = c.buildTextSpan(context: t.element(find.byType(TextField)), withComposing: false);
    expect(span.children, hasLength(2));
    expect(span.toPlainText(), 'Vale 👍');
  });
}
