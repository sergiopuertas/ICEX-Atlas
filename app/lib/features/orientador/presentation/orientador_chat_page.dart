import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/orientador/domain/orientador.dart';
import 'package:icex_atlas/features/orientador/presentation/orientador_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orientador_chat_page.g.dart';

class OrientadorChatState {
  const OrientadorChatState({this.messages = const [], this.sending = false, this.error});

  final List<OrientadorChatMessage> messages;
  final bool sending;
  final Object? error;
}

/// Conversación libre con el Orientador. Se conserva mientras dure la sesión (se puede salir y
/// volver); al cambiar de socio empieza de cero.
@Riverpod(keepAlive: true)
class OrientadorChatController extends _$OrientadorChatController {
  @override
  OrientadorChatState build() {
    ref.watch(sessionUserIdProvider);
    return const OrientadorChatState();
  }

  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty || state.sending) return;
    final conversation = [...state.messages, OrientadorChatMessage.user(body)];
    state = OrientadorChatState(messages: conversation, sending: true);
    try {
      // El contexto del perfil (fase, país, sector) que se ve en el Orientador guiado.
      final context = ref.read(orientadorControllerProvider).query;
      final reply = await ref
          .read(orientadorRepositoryProvider)
          .chat(conversation, context: context);
      if (!ref.mounted) return;
      state = OrientadorChatState(messages: [...state.messages, reply]);
    } on Object catch (e) {
      if (ref.mounted) state = OrientadorChatState(messages: state.messages, error: e);
    }
  }

  void clear() => state = const OrientadorChatState();
}

/// Chat con la IA para preguntas que no encajan en el Orientador guiado.
class OrientadorChatPage extends ConsumerStatefulWidget {
  const OrientadorChatPage({super.key});

  @override
  ConsumerState<OrientadorChatPage> createState() => _OrientadorChatPageState();
}

class _OrientadorChatPageState extends ConsumerState<OrientadorChatPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final v = preset ?? _text.text;
    if (v.trim().isEmpty) return;
    _text.clear();
    final done = ref.read(orientadorChatControllerProvider.notifier).send(v);
    _toBottom();
    await done;
    _toBottom();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final s = ref.watch(orientadorChatControllerProvider);
    final msgs = s.messages;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.orientadorChatTitle),
        actions: [
          if (msgs.isNotEmpty)
            IconButton(
              key: const Key('orientador-chat-clear'),
              tooltip: l.orientadorChatNew,
              onPressed: s.sending
                  ? null
                  : () => ref.read(orientadorChatControllerProvider.notifier).clear(),
              icon: const Icon(Icons.add_comment_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: msgs.isEmpty
                ? _Intro(onPick: _send)
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    itemCount: msgs.length + (s.sending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (s.sending && i == 0) return const _Typing();
                      final m = msgs[msgs.length - 1 - (i - (s.sending ? 1 : 0))];
                      return _Bubble(message: m);
                    },
                  ),
          ),
          if (s.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                s.error is RateLimitedFailure
                    ? l.orientadorRateLimited
                    : ErrorView.messageFor(l, s.error!),
                key: const Key('orientador-chat-error'),
                style: t.bodyMedium?.copyWith(color: IcexColors.destructive),
              ),
            ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: IcexColors.card,
              border: Border(top: BorderSide(color: IcexColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('orientador-chat-input'),
                        controller: _text,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        buildCounter: (
                          _, {
                          required currentLength,
                          required isFocused,
                          maxLength,
                        }) => null,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: l.orientadorChatHint,
                          isDense: true,
                          fillColor: IcexColors.muted,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(24)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (_, v, _) => IconButton.filled(
                        key: const Key('orientador-chat-send'),
                        tooltip: l.messageSend,
                        onPressed: v.text.trim().isEmpty || s.sending ? null : _send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pantalla vacía: qué se puede preguntar y unos ejemplos que se envían con un toque.
class _Intro extends StatelessWidget {
  const _Intro({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final examples = [l.orientadorChatExample1, l.orientadorChatExample2, l.orientadorChatExample3];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(Icons.auto_awesome_rounded, size: 40, color: IcexColors.primary),
        const SizedBox(height: 12),
        Text(l.orientadorChatIntro, style: t.bodyLarge, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        for (final e in examples)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onPressed: () => onPick(e),
              child: Text(e),
            ),
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final OrientadorChatMessage message;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final mine = message.fromUser;
    final fg = mine ? Colors.white : IcexColors.foreground;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.85),
        // Material (y no una decoración) para que las filas de alumni muestren su efecto al tocar.
        child: Material(
          color: mine ? IcexColors.primary : IcexColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: mine ? BorderSide.none : const BorderSide(color: IcexColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  message.texto,
                  style: TextStyle(color: fg, fontSize: 15, height: 1.4),
                ),
                if (message.alumni.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(l.orientadorAlumni, style: t.titleSmall),
                  for (final a in message.alumni)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.nombre),
                      subtitle: a.motivo.isEmpty ? null : Text(a.motivo),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(Routes.profile(a.slug)),
                    ),
                ],
                if (message.aviso != null) ...[
                  const SizedBox(height: 6),
                  Text(message.aviso!, style: t.bodySmall),
                ],
                if (message.restantes != null)
                  Text(l.orientadorRemaining(message.restantes!), style: t.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, left: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text(l.orientadorChatThinking),
          ],
        ),
      ),
    );
  }
}
