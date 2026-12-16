import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/data/feed_repository.dart';
import 'package:icex_atlas/features/feed/domain/mentions.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';

/// Controlador del texto del compositor con menciones: el campo enseña `@Nombre` (resaltado)
/// y guarda aparte a quién se refiere cada uno ([draft]). Al publicar, [encodedText].
class MentionTextController extends TextEditingController {
  MentionTextController({super.text});

  final draft = MentionDraft();

  /// Consulta tras la `@` en el cursor (null si no se está escribiendo una mención).
  ({int start, String query})? get activeQuery {
    final sel = selection;
    if (!sel.isValid || !sel.isCollapsed) return null;
    final q = activeMentionQuery(text, sel.baseOffset);
    if (q == null) return null;
    // Justo detrás de una mención ya elegida («@Ana Ortega |»): no se está buscando nada.
    for (final m in draft.mentions) {
      if (text.startsWith(m.display, q.start) && sel.baseOffset >= q.start + m.display.length) {
        return null;
      }
    }
    return q;
  }

  /// Sustituye la `@consulta` del cursor por la mención elegida y un espacio.
  void insertMention(Mention m) {
    final q = activeQuery;
    final start = q?.start ?? selection.baseOffset.clamp(0, text.length);
    final end = selection.baseOffset.clamp(start, text.length);
    final insert = '${m.display} ';
    draft.add(m);
    value = TextEditingValue(
      text: text.replaceRange(start, end, insert),
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
  }

  /// Escribe una `@` en el cursor (botón de la barra) para empezar una mención.
  void startMention() {
    final sel = selection.isValid ? selection : TextSelection.collapsed(offset: text.length);
    final before = text.substring(0, sel.start);
    final needsSpace = before.isNotEmpty && !RegExp(r'\s$').hasMatch(before);
    final insert = needsSpace ? ' @' : '@';
    value = TextEditingValue(
      text: text.replaceRange(sel.start, sel.end, insert),
      selection: TextSelection.collapsed(offset: sel.start + insert.length),
    );
  }

  /// Texto para el servidor, con el marcado de las menciones que siguen en el texto.
  String encodedText(String trimmed) {
    draft.prune(trimmed);
    return draft.encode(trimmed);
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final mentions = draft.mentions;
    if (mentions.isEmpty || (withComposing && value.isComposingRangeValid)) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    final sorted = [...mentions]..sort((a, b) => b.display.length.compareTo(a.display.length));
    final pattern = RegExp(sorted.map((m) => RegExp.escape(m.display)).join('|'));
    final children = <InlineSpan>[];
    var last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) children.add(TextSpan(text: text.substring(last, m.start)));
      children.add(
        TextSpan(
          text: m.group(0),
          style: const TextStyle(color: IcexColors.primary, fontWeight: FontWeight.w600),
        ),
      );
      last = m.end;
    }
    if (last < text.length) children.add(TextSpan(text: text.substring(last)));
    return TextSpan(style: style, children: children);
  }
}

/// Sugerencias para lo escrito tras «@» (espera 200 ms entre pulsaciones).
// ignore: specify_nonobvious_property_types (tipo interno de Riverpod)
final mentionSuggestionsProvider = FutureProvider.autoDispose.family<MentionSuggestions, String>((
  ref,
  query,
) async {
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  if (query.isNotEmpty) await Future<void>.delayed(const Duration(milliseconds: 200));
  if (cancelled) return (socios: const <ProfileCard>[], clubs: const <MentionClub>[]);
  return await ref.read(feedRepositoryProvider).mentionSuggestions(query);
});

/// Lista de socios y clubs para mencionar, encima de la barra del compositor.
class MentionSuggestionsPanel extends ConsumerWidget {
  const MentionSuggestionsPanel({required this.query, required this.onPick, super.key});

  final String query;
  final ValueChanged<Mention> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(mentionSuggestionsProvider(query));
    final data = async.value;
    final empty = data != null && data.socios.isEmpty && data.clubs.isEmpty;
    return Material(
      key: const Key('mention-suggestions'),
      color: IcexColors.card,
      elevation: 6,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 232),
        child: data == null
            ? const SizedBox(height: 56, child: Center(child: LinearProgressIndicator()))
            : empty
            ? ListTile(dense: true, title: Text(l.mentionNoResults, style: t.bodySmall))
            : ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final p in data.socios)
                    ListTile(
                      key: ValueKey('mention-u-${p.userId}'),
                      dense: true,
                      leading: Avatar.of(p, size: 34),
                      title: Text(p.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: p.headline.isEmpty
                          ? null
                          : Text(p.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: p.isFollowing
                          ? Text(l.mentionInYourNetwork, style: t.labelSmall)
                          : null,
                      onTap: () =>
                          onPick(Mention(kind: MentionKind.socio, id: p.userId, nombre: p.nombre)),
                    ),
                  for (final c in data.clubs)
                    ListTile(
                      key: ValueKey('mention-c-${c.id}'),
                      dense: true,
                      leading: const CircleAvatar(
                        radius: 17,
                        backgroundColor: IcexColors.muted,
                        child: Icon(Icons.groups_rounded, size: 18, color: IcexColors.primary),
                      ),
                      title: Text(c.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [if (c.ciudad != null) c.ciudad!, l.clubMembers(c.miembros)].join(' · '),
                        maxLines: 1,
                      ),
                      onTap: () =>
                          onPick(Mention(kind: MentionKind.club, id: c.id, nombre: c.nombre)),
                    ),
                ],
              ),
      ),
    );
  }
}
