import 'dart:async';

import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/lifecycle/app_foreground.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';
import 'package:icex_atlas/features/messaging/domain/messaging.dart';
import 'package:icex_atlas/features/notifications/application/unread_counts.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'chat_controller.g.dart';

final _uuidRe = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

class ChatState {
  const ChatState({
    required this.other,
    required this.messages,
    required this.categoria,
    this.conversationId,
    this.otherLastReadId,
    this.hasMore = false,
    this.offline = false,
    this.muted = false,
  });

  final ProfileCard other;
  final List<Message> messages;
  final Categoria categoria;
  final String? conversationId;
  final String? otherLastReadId;
  final bool hasMore;
  final bool offline;

  /// Conversación silenciada: sin avisos de mensajes nuevos.
  final bool muted;

  bool get isNew => conversationId == null;

  ChatState copyWith({
    List<Message>? messages,
    Categoria? categoria,
    String? conversationId,
    String? otherLastReadId,
    bool? hasMore,
    bool? offline,
    bool? muted,
  }) => ChatState(
    other: other,
    messages: messages ?? this.messages,
    categoria: categoria ?? this.categoria,
    conversationId: conversationId ?? this.conversationId,
    otherLastReadId: otherLastReadId ?? this.otherLastReadId,
    hasMore: hasMore ?? this.hasMore,
    offline: offline ?? this.offline,
    muted: muted ?? this.muted,
  );

  /// Estado visible de un mensaje propio: enviando → enviado → leído (doble check).
  DeliveryStatus statusOf(Message m) {
    if (m.status == DeliveryStatus.enviando || m.status == DeliveryStatus.error) return m.status;
    final read = otherLastReadId;
    return read != null && read.compareTo(m.id) >= 0
        ? DeliveryStatus.leido
        : DeliveryStatus.enviado;
  }
}

/// Mezcla ordenada por id (UUIDv7 = orden temporal), sin duplicados; el confirmado gana.
List<Message> mergeMessages(List<Message> a, List<Message> b) {
  final byId = <String, Message>{};
  for (final m in [...a, ...b]) {
    final prev = byId[m.id];
    if (prev == null || prev.status != DeliveryStatus.enviado) byId[m.id] = m;
  }
  return byId.values.toList()..sort((x, y) => x.id.compareTo(y.id));
}

@riverpod
class ChatController extends _$ChatController {
  StreamSubscription<ConversationEvent>? _sub;
  final _older = PageLoader();

  /// Páginas que se piden como mucho al reconectar antes de saltar a lo más reciente.
  static const _maxCatchUpPages = 4;

  /// Marcar como leído una vez por ráfaga de mensajes entrantes (no una por mensaje).
  final _readBurst = Debouncer(realtimeBurstWindow);

  /// Lo que falta por marcar como leído mientras corre la ráfaga (para no perderlo al salir).
  ({String conversationId, String messageId})? _pendingRead;

  void _markReadSoon() {
    _pendingRead = _lastUnread(state.value);
    _readBurst(() {
      _pendingRead = null;
      final s = ref.mounted ? state.value : null;
      if (s != null) unawaited(_markRead(s));
    });
  }

  String _meId = '';
  String get _me => _meId;

  @override
  Future<ChatState> build({String? conversationId, String? toUserId}) async {
    _meId = ref.read(sessionUserIdProvider) ?? '';
    final repo = ref.read(messagingRepositoryProvider);
    final unread = ref.read(unreadProvider.notifier);
    ref.onDispose(() {
      // Si al salir quedaba pendiente marcar como leído (llegó un mensaje justo antes), se
      // marca ahora: si no, el aviso de «mensaje nuevo» seguía encendido tras salir del chat.
      final pending = _readBurst.isPending ? _pendingRead : null;
      _readBurst.dispose();
      unawaited(_sub?.cancel());
      if (pending != null) {
        unawaited(
          repo
              .markRead(pending.conversationId, pending.messageId)
              .then((_) => unread.refresh())
              .catchError((Object _) {}),
        );
      }
    });
    final outbox = ref.read(messageOutboxProvider);
    // En segundo plano se corta Realtime: al volver se piden los mensajes que faltan.
    ref.listen(appForegroundProvider, (_, _) => unawaited(_catchUpQuietly()));

    var convId = conversationId;
    ProfileCard? other;
    if (convId == null && toUserId != null) {
      // Deep link mensajes?to=<perfil>: acepta user_id o slug.
      other = _uuidRe.hasMatch(toUserId)
          ? (await ref.read(profilesRepositoryProvider).getProfile(userId: toUserId)).card
          : (await ref.read(profilesRepositoryProvider).getProfile(slug: toUserId)).card;
      convId = await repo.findDirect(other.userId);
    }
    if (convId == null) {
      final pending = await outbox.pending(toUserId: other!.userId, senderId: _me);
      return ChatState(other: other, messages: pending, categoria: Categoria.networking);
    }

    final cached = await outbox.cached(convId);
    try {
      final conv = await repo.conversation(convId);
      final batch = await repo.messages(convId);
      await outbox.cache(batch.items);
      final pending = await outbox.pending(conversationId: convId, senderId: _me);
      _listen(convId);
      final state = ChatState(
        other: conv.otro,
        conversationId: convId,
        categoria: conv.categoria,
        otherLastReadId: conv.otroUltimoLeidoId,
        muted: conv.silenciado,
        messages: mergeMessages(batch.items, pending),
        hasMore: batch.hasMore,
      );
      unawaited(_markRead(state));
      return state;
    } on NetworkFailure {
      if (cached.isEmpty || other == null) rethrow;
      final pending = await outbox.pending(conversationId: convId, senderId: _me);
      return ChatState(
        other: other,
        conversationId: convId,
        categoria: Categoria.networking,
        messages: mergeMessages(cached, pending),
        offline: true,
      );
    }
  }

  void _listen(String convId) {
    unawaited(_sub?.cancel());
    _sub = ref.read(realtimeGatewayProvider).conversation(convId).listen(_onEvent);
  }

  Future<void> _onEvent(ConversationEvent e) async {
    if (state.value == null) return;
    switch (e) {
      case MessageCreated(:final message):
        await ref.read(messageOutboxProvider).cache([message]);
        // Releer el estado DESPUÉS del await: si llegan dos mensajes seguidos, usar el estado
        // capturado antes perdía el primero.
        final s = ref.mounted ? state.value : null;
        if (s == null) return;
        state = AsyncData(s.copyWith(messages: mergeMessages(s.messages, [message])));
        if (message.remitenteId != _me) _markReadSoon();
      case MessageRead(:final userId, :final messageId):
        final s = state.value!;
        if (userId != _me) state = AsyncData(s.copyWith(otherLastReadId: messageId));
      case Resubscribed():
        await _catchUpQuietly();
    }
  }

  Future<void> _catchUpQuietly() async {
    try {
      await catchUp();
    } on Object {
      // Se reintentará en el siguiente evento, al volver a la app o al reabrir.
    }
  }

  /// Tras reconectar: pide por API los mensajes posteriores al último conocido.
  Future<void> catchUp() async {
    final s = state.value;
    final convId = s?.conversationId;
    if (s == null || convId == null) return;
    final repo = ref.read(messagingRepositoryProvider);
    final outbox = ref.read(messageOutboxProvider);
    var last = s.messages.where((m) => m.status == DeliveryStatus.enviado).lastOrNull?.id;
    final missed = <Message>[];
    // Lo que falta también llega por páginas: con una sola petición, tras una ausencia larga
    // quedaba un hueco en medio de la conversación.
    var complete = false;
    for (var i = 0; i < _maxCatchUpPages && !complete; i++) {
      final batch = await repo.messages(convId, after: last);
      missed.addAll(batch.items);
      complete = !batch.hasMore || batch.items.isEmpty || last == null;
      last = batch.items.lastOrNull?.id ?? last;
    }
    // Demasiado atraso: se empieza por lo más reciente y lo anterior se carga al subir.
    final latest = complete ? null : await repo.messages(convId);
    await outbox.cache(latest?.items ?? missed);
    final now = ref.mounted ? state.value : null;
    if (now == null) return;
    state = AsyncData(
      latest == null
          ? now.copyWith(messages: mergeMessages(now.messages, missed), offline: false)
          : now.copyWith(
              messages: mergeMessages(
                latest.items,
                now.messages.where((m) => m.status != DeliveryStatus.enviado).toList(),
              ),
              hasMore: latest.hasMore,
              offline: false,
            ),
    );
    unawaited(_markRead(state.value!));
  }

  /// Página anterior. Solo una petición a la vez: el listener de scroll la pide en cada
  /// píxel cerca del final y antes se lanzaban decenas de consultas iguales.
  Future<void> loadOlder() => _older.run(() async {
    final s = state.value;
    final convId = s?.conversationId;
    if (s == null || convId == null || !s.hasMore || s.messages.isEmpty) return;
    final first = s.messages.first.id;
    final batch = await ref.read(messagingRepositoryProvider).messages(convId, before: first);
    final now = ref.mounted ? state.value : null;
    // Si entretanto se saltó a lo más reciente, esta página ya no va a continuación.
    if (now == null || now.messages.firstOrNull?.id != first) return;
    state = AsyncData(
      now.copyWith(messages: mergeMessages(batch.items, now.messages), hasMore: batch.hasMore),
    );
  });

  /// Envío: UUIDv7 → Drift «enviando» → api.send_message → «enviado».
  /// Envía [text]; con [replyTo], como respuesta a ese mensaje (se ve citado encima).
  Future<void> send(String text, {Message? replyTo}) async {
    final s = state.value;
    final body = text.trim();
    if (s == null || body.isEmpty) return;
    final outbox = ref.read(messageOutboxProvider);
    final id = ref.read(idGeneratorProvider).next();
    final local = await outbox.enqueue(
      id: id,
      senderId: _me,
      cuerpo: body,
      conversationId: s.conversationId,
      toUserId: s.isNew ? s.other.userId : null,
      categoria: s.isNew ? s.categoria : null,
      replyTo: replyTo == null ? null : MessageQuote.of(replyTo),
    );
    if (!ref.mounted) return;
    ref.read(uiSoundsProvider).play(UiSound.send);
    final now = state.value ?? s;
    state = AsyncData(now.copyWith(messages: mergeMessages(now.messages, [local])));
    await _deliver(id);
  }

  Future<void> retry(String messageId) async {
    await ref.read(messageOutboxProvider).markForRetry(messageId);
    final s = ref.mounted ? state.value : null;
    if (s == null) return;
    state = AsyncData(
      s.copyWith(
        messages: [
          for (final m in s.messages)
            if (m.id == messageId) m.withStatus(DeliveryStatus.enviando) else m,
        ],
      ),
    );
    await _deliver(messageId);
  }

  Future<void> _deliver(String id) async {
    Message? sent;
    var failed = false;
    try {
      sent = await ref.read(messageOutboxProvider).deliver(id);
    } on AppFailure {
      failed = true;
    }
    // Si se salió del chat durante el envío, el outbox ya guardó el resultado: nada que pintar.
    // (Antes: «Cannot use the Ref after it has been disposed».)
    if (!ref.mounted) return;
    final s = state.value;
    if (s == null) return;
    if (sent != null) {
      final first = s.isNew;
      state = AsyncData(
        s.copyWith(
          conversationId: sent.conversationId,
          messages: mergeMessages(s.messages.where((m) => m.id != id).toList(), [sent]),
          offline: false,
        ),
      );
      if (first) _listen(sent.conversationId);
      ref.invalidate(conversationsControllerProvider);
    } else {
      state = AsyncData(
        s.copyWith(
          offline: !failed,
          messages: [
            for (final m in s.messages)
              if (m.id == id)
                m.withStatus(failed ? DeliveryStatus.error : DeliveryStatus.enviando)
              else
                m,
          ],
        ),
      );
    }
  }

  Future<void> setCategory(Categoria c) async {
    final s = state.value;
    if (s == null || s.categoria == c) return;
    state = AsyncData(s.copyWith(categoria: c));
    if (s.conversationId == null) return;
    try {
      await ref.read(messagingRepositoryProvider).setCategory(s.conversationId!, c);
      if (ref.mounted) ref.invalidate(conversationsControllerProvider);
    } on Object {
      if (ref.mounted) state = AsyncData(state.value!.copyWith(categoria: s.categoria));
      rethrow;
    }
  }

  /// Silenciar / volver a recibir avisos. Optimista; si falla, se deshace y se relanza.
  Future<void> setMuted({required bool muted}) async {
    final s = state.value;
    final conv = s?.conversationId;
    if (s == null || conv == null || s.muted == muted) return;
    state = AsyncData(s.copyWith(muted: muted));
    try {
      await ref.read(messagingRepositoryProvider).setMuted(conv, muted: muted);
      if (ref.mounted) ref.invalidate(conversationsControllerProvider);
    } on Object {
      if (ref.mounted) state = AsyncData(state.value!.copyWith(muted: s.muted));
      rethrow;
    }
  }

  /// Último mensaje recibido (de la otra persona) que se puede marcar como leído.
  ({String conversationId, String messageId})? _lastUnread(ChatState? s) {
    final conv = s?.conversationId;
    if (s == null || conv == null) return null;
    final last = s.messages
        .where((m) => m.remitenteId != _me && m.status == DeliveryStatus.enviado)
        .lastOrNull;
    return last == null ? null : (conversationId: conv, messageId: last.id);
  }

  Future<void> _markRead(ChatState s) async {
    final target = _lastUnread(s);
    if (target == null) return;
    try {
      await ref.read(messagingRepositoryProvider).markRead(target.conversationId, target.messageId);
      if (!ref.mounted) return;
      unawaited(ref.read(unreadProvider.notifier).refresh());
      // La lista de chats también: su punto de «no leído» se apaga al volver a ella.
      ref.invalidate(conversationsControllerProvider);
    } on Object {
      // se marcará en la próxima apertura
    }
  }
}

/// Lista de chats, por lotes. [total] cuenta también los que faltan por cargar.
class ConversationsState extends CursorPage<Conversation> {
  const ConversationsState({required super.items, this.categoria, super.nextCursor, super.total});

  final Categoria? categoria;
}

@riverpod
class ConversationsController extends _$ConversationsController {
  static const pageSize = 30;

  /// Tope de filas que admite el servidor en una petición.
  static const _maxBatch = 100;

  /// Filtro elegido. Vive fuera del estado para sobrevivir a `invalidateSelf()`: antes, cada
  /// mensaje entrante (evento Realtime) recargaba la lista y borraba el filtro de categoría.
  Categoria? _categoria;

  /// Lo último cargado, para que recargar (cada mensaje nuevo lo hace) no devuelva la lista a la
  /// primera página a quien estaba más abajo.
  ConversationsState? _loaded;
  String? _userId;
  final _loader = PageLoader();

  @override
  Future<ConversationsState> build() async {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId != _userId) _loaded = null;
    _userId = userId;
    if (userId != null) {
      // Recargar la lista una vez por ráfaga de eventos, no una por mensaje.
      final burst = Debouncer(realtimeBurstWindow);
      final sub = ref
          .read(realtimeGatewayProvider)
          .userEvents(userId)
          .where((e) => e.affectsInbox)
          .listen((_) => burst(ref.invalidateSelf));
      // Lo que llegó con la app en segundo plano no avisa por Realtime.
      ref.listen(appForegroundProvider, (_, _) => burst(ref.invalidateSelf));
      ref.onDispose(() {
        burst.dispose();
        unawaited(sub.cancel());
      });
    }
    return await _load(_categoria);
  }

  /// Pide de nuevo lo que ya estaba cargado (hasta [_maxBatch]) y conserva lo que hubiera más
  /// abajo: lo que cambia sube al principio, así que el resto sigue igual.
  Future<ConversationsState> _load(Categoria? c) async {
    int loadedCount() => _loaded?.categoria == c ? _loaded?.items.length ?? 0 : 0;
    // El total de no leídos lo lleva `unreadProvider` (la pantalla lo lee de ahí): antes se
    // pedía otra vez aquí, en serie tras la lista, en cada carga.
    final page = await ref
        .read(messagingRepositoryProvider)
        .conversations(categoria: c, limit: loadedCount().clamp(pageSize, _maxBatch));
    final before = loadedCount() > page.items.length && page.hasMore ? _loaded : null;
    final ids = page.items.map((x) => x.id).toSet();
    final below = [
      for (final x in before?.items ?? const <Conversation>[])
        if (!ids.contains(x.id) && _isBelow(x, page.items.last)) x,
    ];
    final next = ConversationsState(
      items: [...page.items, ...below],
      categoria: c,
      nextCursor: below.isEmpty ? page.nextCursor : before!.nextCursor,
      total: page.total,
    );
    if (_categoria == c) _loaded = next;
    return next;
  }

  /// Mismo orden que el servidor: último mensaje más reciente primero; a igualdad, por id.
  static bool _isBelow(Conversation x, Conversation last) {
    final (a, b) = (x.ultimoMensajeEn, last.ultimoMensajeEn);
    if (a == null || b == null) return a == null;
    final byDate = a.compareTo(b);
    return byDate < 0 || (byDate == 0 && x.id.compareTo(last.id) < 0);
  }

  Future<void> loadMore() => _loader.run(() async {
    final cursor = state.value?.nextCursor;
    final c = _categoria;
    if (cursor == null || state.isLoading) return;
    final page = await ref
        .read(messagingRepositoryProvider)
        .conversations(categoria: c, cursor: cursor);
    final now = ref.mounted ? state.value : null;
    if (now == null || now.categoria != c || now.nextCursor != cursor) return;
    final all = now.append(page, idOf: (x) => x.id);
    state = AsyncData(
      _loaded = ConversationsState(
        items: all.items,
        categoria: c,
        nextCursor: all.nextCursor,
        total: all.total,
      ),
    );
  });

  Future<void> filter(Categoria? c) async {
    _categoria = c;
    // Se mantiene la lista anterior visible mientras carga (sin parpadeo a «cargando»).
    final next = await AsyncValue.guard(() => _load(c));
    if (ref.mounted && _categoria == c) state = next;
  }
}
