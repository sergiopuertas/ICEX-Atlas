import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/presentation/post_actions.dart' show showReportSheet;
import 'package:icex_atlas/features/messaging/application/chat_controller.dart';
import 'package:icex_atlas/features/messaging/domain/messaging.dart';
import 'package:icex_atlas/features/social/data/social_repository.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/badges.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/emoji_text.dart';
import 'package:intl/intl.dart';

/// Icono por categoría de conversación.
IconData categoriaIcon(Categoria c) => switch (c) {
  Categoria.solicitudInformacion => Icons.help_outline_rounded,
  Categoria.oportunidadLaboral => Icons.work_outline_rounded,
  Categoria.mentoria => Icons.school_outlined,
  Categoria.networking => Icons.handshake_outlined,
  Categoria.evento => Icons.event_outlined,
  Categoria.colaboracionEmpresarial => Icons.business_outlined,
};

/// Vista de chat: cabecera con fase/promoción/empresa del contacto y categoría.
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({this.conversationId, this.toUserId, super.key});

  final String? conversationId;
  final String? toUserId;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _text = EmojiTextEditingController();
  final _scroll = ScrollController();
  final _inputFocus = FocusNode();

  /// Mensaje al que se está respondiendo (se ve encima del campo de texto).
  Message? _replyTo;

  ChatControllerProvider get _provider =>
      chatControllerProvider(conversationId: widget.conversationId, toUserId: widget.toUserId);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        ref.read(_provider.notifier).loadOlder().ignore();
      }
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final v = _text.text;
    if (v.trim().isEmpty) return;
    final replyTo = _replyTo;
    _text.clear();
    setState(() => _replyTo = null);
    unawaited(HapticFeedback.selectionClick());
    try {
      await ref.read(_provider.notifier).send(v, replyTo: replyTo);
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(AppLocalizations.of(context), e));
    }
    if (_scroll.hasClients && _scroll.offset > 0) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _reply(Message m) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _replyTo = m);
    _inputFocus.requestFocus();
  }

  Future<void> _pickCategory(Categoria current) async {
    final l = AppLocalizations.of(context);
    final c = await showModalBottomSheet<Categoria>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(l.messageCategory, style: Theme.of(c).textTheme.titleMedium),
            ),
            for (final cat in Categoria.values)
              ListTile(
                leading: Icon(categoriaIcon(cat)),
                title: Text(cat.label),
                trailing: cat == current
                    ? const Icon(Icons.check, color: IcexColors.primary)
                    : null,
                onTap: () => Navigator.pop(c, cat),
              ),
          ],
        ),
      ),
    );
    if (c == null || !mounted) return;
    try {
      await ref.read(_provider.notifier).setCategory(c);
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }

  Future<void> _toggleMute(ChatState s) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(_provider.notifier).setMuted(muted: !s.muted);
      if (mounted) showSnack(context, s.muted ? l.chatUnmuted : l.chatMuted);
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }

  Future<void> _confirmBlock(ChatState s) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.profileBlock),
        content: Text(l.profileBlockConfirm(s.other.nombre)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: IcexColors.destructive),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.profileBlock),
          ),
        ],
      ),
    );
    if (!(ok ?? false) || !mounted) return;
    try {
      await ref.read(socialRepositoryProvider).block(s.other.userId);
      ref.invalidate(conversationsControllerProvider);
      if (!mounted) return;
      showSnack(context, l.profileBlocked(s.other.nombre));
      context.canPop() ? context.pop() : context.go(Routes.messages);
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }

  Widget _menu(ChatState s) {
    final l = AppLocalizations.of(context);
    Widget item(IconData icon, String text, {Color? color}) => ListTile(
      leading: Icon(icon, color: color),
      title: Text(text),
      contentPadding: EdgeInsets.zero,
    );
    return PopupMenuButton<String>(
      key: const Key('chat-menu'),
      tooltip: l.moreOptions,
      onSelected: (v) => switch (v) {
        'mute' => unawaited(_toggleMute(s)),
        'profile' => unawaited(context.push<void>(Routes.profile(s.other.slug))),
        'report' => unawaited(showReportSheet(context, ref, ReportTarget.perfil, s.other.userId)),
        _ => unawaited(_confirmBlock(s)),
      },
      itemBuilder: (_) => [
        if (!s.isNew)
          PopupMenuItem(
            key: const Key('chat-mute'),
            value: 'mute',
            child: s.muted
                ? item(Icons.notifications_active_outlined, l.chatUnmute)
                : item(Icons.notifications_off_outlined, l.chatMute),
          ),
        PopupMenuItem(value: 'profile', child: item(Icons.person_outline, l.chatViewProfile)),
        PopupMenuItem(value: 'report', child: item(Icons.flag_outlined, l.report)),
        PopupMenuItem(
          value: 'block',
          child: item(Icons.block, l.profileBlock, color: IcexColors.destructive),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final chat = ref.watch(_provider);
    final me = ref.watch(sessionUserIdProvider) ?? '';
    final value = chat.value;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.messages),
        ),
        titleSpacing: 0,
        title: value == null ? null : _ChatHeader(state: value),
        actions: [if (value != null) _menu(value)],
        bottom: value == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(40),
                child: _CategoryStrip(
                  categoria: value.categoria,
                  onTap: () => _pickCategory(value.categoria),
                ),
              ),
      ),
      body: switch (chat) {
        AsyncValue(:final value?) => Column(
          children: [
            if (value.offline)
              Material(
                color: IcexColors.promoTag,
                child: InkWell(
                  onTap: () => ref.read(_provider.notifier).catchUp().ignore(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l.errorNetwork)),
                        Text(l.retry, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: GestureDetector(
                // Solo para cerrar el teclado: no es un control para el lector de pantalla.
                excludeFromSemantics: true,
                onTap: () => FocusScope.of(context).unfocus(),
                child: value.messages.isEmpty
                    ? _EmptyChat(state: value)
                    : _MessageList(
                        state: value,
                        me: me,
                        controller: _scroll,
                        onRetry: (id) => ref.read(_provider.notifier).retry(id).ignore(),
                        onReport: (id) =>
                            unawaited(showReportSheet(context, ref, ReportTarget.mensaje, id)),
                        onReply: _reply,
                      ),
              ),
            ),
            _ChatInput(
              controller: _text,
              focusNode: _inputFocus,
              onSend: _send,
              replyTo: _replyTo,
              replyAuthor: _replyTo == null
                  ? null
                  : (_replyTo!.remitenteId == me ? l.chatYou : value.other.nombre),
              onCancelReply: () => setState(() => _replyTo = null),
            ),
          ],
        ),
        AsyncValue(:final error?) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(_provider),
        ),
        _ => const LoadingView(),
      },
    );
  }
}

/// Lista invertida con separadores de día y agrupación de mensajes consecutivos del
/// mismo remitente (menos espacio y una sola «cola» por grupo, como en WhatsApp).
class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.state,
    required this.me,
    required this.controller,
    required this.onRetry,
    required this.onReport,
    required this.onReply,
  });

  final ChatState state;
  final String me;
  final ScrollController controller;
  final ValueChanged<String> onRetry;
  final ValueChanged<String> onReport;
  final ValueChanged<Message> onReply;

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal();
    final y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }

  static bool _grouped(Message a, Message b) =>
      a.remitenteId == b.remitenteId &&
      _sameDay(a.createdAt, b.createdAt) &&
      b.createdAt.difference(a.createdAt).abs() < const Duration(minutes: 5);

  @override
  Widget build(BuildContext context) {
    final msgs = state.messages;
    return ListView.builder(
      controller: controller,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: msgs.length,
      itemBuilder: (_, i) {
        // i = 0 es el último mensaje (lista invertida).
        final idx = msgs.length - 1 - i;
        final m = msgs[idx];
        final prev = idx > 0 ? msgs[idx - 1] : null;
        final next = idx < msgs.length - 1 ? msgs[idx + 1] : null;
        final newDay = prev == null || !_sameDay(prev.createdAt, m.createdAt);
        final firstOfGroup = prev == null || newDay || !_grouped(prev, m);
        final lastOfGroup = next == null || !_grouped(m, next);
        return Column(
          key: ValueKey(m.id),
          children: [
            if (newDay) _DaySeparator(m.createdAt),
            Padding(
              padding: EdgeInsets.only(top: firstOfGroup ? 8 : 2),
              child: MessageBubble(
                message: m,
                mine: m.remitenteId == me,
                status: state.statusOf(m),
                tail: lastOfGroup,
                onRetry: () => onRetry(m.id),
                onReport: m.remitenteId == me ? null : () => onReport(m.id),
                // Solo se responde a lo que ya está en el servidor (lo citado debe existir allí).
                onReply:
                    m.status == DeliveryStatus.enviado && state.statusOf(m) != DeliveryStatus.error
                    ? () => onReply(m)
                    : null,
                quoteAuthor: switch (m.respuesta) {
                  null => null,
                  final q when q.remitenteId == me => AppLocalizations.of(context).chatYou,
                  _ => state.other.nombre,
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = date.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    final label = switch (diff) {
      0 => l.today,
      1 => l.yesterday,
      < 7 => toBeginningOfSentenceCase(DateFormat.EEEE('es').format(d)),
      _ => DateFormat(d.year == now.year ? 'd MMM' : 'd MMM y', 'es').format(d),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: IcexColors.muted,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// Categoría de la conversación, visible y modificable bajo la cabecera.
class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.categoria, required this.onTap});

  final Categoria categoria;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '${l.messageCategory}: ${categoria.label}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: IcexColors.card,
            border: Border(bottom: BorderSide(color: IcexColors.border)),
          ),
          child: Row(
            children: [
              Icon(categoriaIcon(categoria), size: 16, color: IcexColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  categoria.label,
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(l.change, style: t.bodySmall?.copyWith(color: IcexColors.primary)),
              const Icon(Icons.expand_more, size: 18, color: IcexColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final o = state.other;
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 24),
        Center(child: Avatar.of(o, size: 88, ring: true)),
        const SizedBox(height: 12),
        Text(o.nombre, style: t.titleLarge, textAlign: TextAlign.center),
        if (o.headline.isNotEmpty)
          Text(o.headline, style: t.bodyMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Center(
          child: PhasePromoRow(fase: o.fase, promocion: o.promocion),
        ),
        const SizedBox(height: 20),
        Text(
          l.newConversation(o.nombre),
          style: t.bodyMedium?.copyWith(color: IcexColors.mutedForeground),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Campo de mensaje: píldora + botón circular. Solo se reconstruye el botón al escribir
/// (antes cada tecla reconstruía toda la página, lista de mensajes incluida).
class _ChatInput extends StatelessWidget {
  const _ChatInput({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onCancelReply,
    this.replyTo,
    this.replyAuthor,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final Message? replyTo;
  final String? replyAuthor;
  final VoidCallback onCancelReply;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const radius = BorderRadius.all(Radius.circular(24));
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: IcexColors.card,
        border: Border(top: BorderSide(color: IcexColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (replyTo case final r?)
              _ReplyBanner(author: replyAuthor ?? '', text: r.cuerpo, onCancel: onCancelReply),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('chat-input'),
                      controller: controller,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 4000,
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                          null,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      decoration: InputDecoration(
                        hintText: l.messageHint,
                        isDense: true,
                        fillColor: IcexColors.muted,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: const OutlineInputBorder(
                          borderRadius: radius,
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: const OutlineInputBorder(
                          borderRadius: radius,
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: radius,
                          borderSide: BorderSide(color: IcexColors.primary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (_, v, _) => IconButton.filled(
                      key: const Key('chat-send'),
                      tooltip: l.messageSend,
                      onPressed: v.text.trim().isEmpty ? null : onSend,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «Respondiendo a Ana: …» encima del campo de texto, con una X para cancelar.
class _ReplyBanner extends StatelessWidget {
  const _ReplyBanner({required this.author, required this.text, required this.onCancel});

  final String author;
  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      key: const Key('chat-reply-banner'),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: _Quote(
              author: l.chatReplyingTo(author),
              text: text,
              color: IcexColors.primary,
              background: IcexColors.muted,
            ),
          ),
          IconButton(
            key: const Key('chat-reply-cancel'),
            tooltip: l.chatReplyCancel,
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

/// Bloque citado: barra de color a la izquierda, autor y dos líneas del mensaje.
class _Quote extends StatelessWidget {
  const _Quote({
    required this.author,
    required this.text,
    required this.color,
    required this.background,
    this.textColor = IcexColors.foreground,
  });

  final String author;
  final String text;
  final Color color;
  final Color background;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
      border: Border(left: BorderSide(color: color, width: 3)),
    ),
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13),
        ),
        EmojiText(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: textColor.withValues(alpha: 0.85), fontSize: 13),
        ),
      ],
    ),
  );
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final o = state.other;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => context.push(Routes.profile(o.slug)),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Avatar.of(o, size: 38, ring: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.nombre,
                    style: t.titleSmall?.copyWith(color: Colors.white),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      PhaseBadge(o.fase, compact: true, onDark: true),
                      const SizedBox(width: 4),
                      PromoBadge(o.promocion, compact: true),
                      if (o.empresa != null) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            o.empresa!,
                            style: t.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.mine,
    required this.status,
    required this.onRetry,
    this.tail = true,
    this.onReport,
    this.onReply,
    this.quoteAuthor,
    super.key,
  });

  final Message message;
  final bool mine;
  final DeliveryStatus status;
  final VoidCallback onRetry;

  /// Mensajes de la otra persona: la pulsación larga ofrece también «Denunciar».
  final VoidCallback? onReport;

  /// Último mensaje de un grupo: lleva la esquina «de cola».
  final bool tail;

  /// Responder a este mensaje (pulsación larga › Responder, o deslizar a la derecha).
  final VoidCallback? onReply;

  /// Quién escribió el mensaje citado («Tú» o el nombre), si es una respuesta.
  final String? quoteAuthor;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final time = DateFormat.Hm('es').format(message.createdAt.toLocal());
    final fg = mine ? Colors.white : IcexColors.foreground;
    final (icon, statusLabel) = switch (status) {
      DeliveryStatus.enviando => (Icons.schedule, l.messageSending),
      DeliveryStatus.enviado => (Icons.done, l.messageSent),
      DeliveryStatus.leido => (Icons.done_all, l.messageRead),
      DeliveryStatus.error => (Icons.error_outline, l.messageFailed),
    };
    const r = Radius.circular(18);
    const small = Radius.circular(4);
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
      padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
      decoration: BoxDecoration(
        color: mine ? IcexColors.primary : IcexColors.card,
        border: mine ? null : Border.all(color: IcexColors.border),
        borderRadius: BorderRadius.only(
          topLeft: r,
          topRight: r,
          bottomLeft: !mine && tail ? small : r,
          bottomRight: mine && tail ? small : r,
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 8,
        children: [
          if (message.respuesta case final q?)
            Padding(
              key: const Key('message-quote'),
              padding: const EdgeInsets.only(bottom: 4),
              child: Semantics(
                label: l.chatQuotedMessage(quoteAuthor ?? '', q.cuerpo),
                excludeSemantics: true,
                child: _Quote(
                  author: quoteAuthor ?? '',
                  text: q.cuerpo,
                  color: mine ? Colors.white : IcexColors.primary,
                  background: mine ? Colors.white.withValues(alpha: 0.16) : IcexColors.muted,
                  textColor: fg,
                ),
              ),
            ),
          EmojiText(message.cuerpo, style: TextStyle(color: fg, fontSize: 15, height: 1.35)),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 11)),
                if (mine) ...[
                  const SizedBox(width: 3),
                  Icon(
                    icon,
                    size: 14,
                    color: status == DeliveryStatus.leido
                        ? IcexColors.accent
                        : fg.withValues(alpha: 0.85),
                    semanticLabel: statusLabel,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    final failed = status == DeliveryStatus.error;
    Future<void> copy() async {
      await Clipboard.setData(ClipboardData(text: message.cuerpo));
      if (context.mounted) showSnack(context, l.copied);
    }

    final report = onReport;
    final reply = onReply;
    Future<void> actions() async {
      if (report == null && reply == null) {
        await copy();
        return;
      }
      final v = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reply != null)
                ListTile(
                  key: const Key('message-reply'),
                  leading: const Icon(Icons.reply_rounded),
                  title: Text(l.chatReply),
                  onTap: () => Navigator.pop(c, 'reply'),
                ),
              ListTile(
                key: const Key('message-copy'),
                leading: const Icon(Icons.copy_rounded),
                title: Text(l.copyText),
                onTap: () => Navigator.pop(c, 'copy'),
              ),
              if (report != null)
                ListTile(
                  key: const Key('message-report'),
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(l.report),
                  onTap: () => Navigator.pop(c, 'report'),
                ),
            ],
          ),
        ),
      );
      if (v == 'copy') await copy();
      if (v == 'report') report?.call();
      if (v == 'reply') reply?.call();
    }

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      // Copiar (pulsación larga) llega al lector de pantalla como acción «Copiar» del
      // mensaje; el gesto en sí no se anuncia como un botón diminuto.
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: l.chatReply): ?reply,
          CustomSemanticsAction(label: l.copyText): copy,
          CustomSemanticsAction(label: l.report): ?report,
        },
        onTap: failed ? onRetry : null,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: failed ? onRetry : null,
          onLongPress: actions,
          child: _SwipeToReply(
            onReply: reply,
            child: Column(
              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Opacity(opacity: failed ? 0.7 : 1, child: bubble),
                if (failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 4),
                    child: Text(
                      l.messageFailedTapRetry,
                      style: const TextStyle(color: IcexColors.destructive, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Deslizar un mensaje hacia la derecha para responderlo (como en WhatsApp): el mensaje se
/// desplaza con el dedo, aparece la flecha y, pasado el umbral, se activa al soltar.
class _SwipeToReply extends StatefulWidget {
  const _SwipeToReply({required this.child, this.onReply});

  final Widget child;
  final VoidCallback? onReply;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply> {
  static const _threshold = 56.0;
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    final onReply = widget.onReply;
    if (onReply == null) return widget.child;
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragUpdate: (d) => setState(() => _dx = (_dx + d.delta.dx).clamp(0, 80)),
      onHorizontalDragEnd: (_) {
        if (_dx >= _threshold) onReply();
        setState(() => _dx = 0);
      },
      onHorizontalDragCancel: () => setState(() => _dx = 0),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_dx > 8)
            Opacity(
              opacity: (_dx / _threshold).clamp(0, 1),
              child: const Icon(Icons.reply_rounded, color: IcexColors.mutedForeground),
            ),
          Transform.translate(offset: Offset(_dx, 0), child: widget.child),
        ],
      ),
    );
  }
}
