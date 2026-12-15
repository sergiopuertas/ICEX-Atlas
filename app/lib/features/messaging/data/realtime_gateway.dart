import 'dart:async';

import 'package:icex_atlas/features/messaging/domain/messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Evento de Realtime en una conversación.
sealed class ConversationEvent {
  const ConversationEvent();
}

final class MessageCreated extends ConversationEvent {
  const MessageCreated(this.message);

  final Message message;
}

final class MessageRead extends ConversationEvent {
  const MessageRead({required this.userId, required this.messageId});

  final String userId;
  final String messageId;
}

/// Reconexión: la app debe pedir por API lo posterior al último mensaje conocido.
final class Resubscribed extends ConversationEvent {
  const Resubscribed();
}

/// Evento del canal personal `user:<id>`.
///   kind = 'conversation'  no leídos de una conversación han cambiado
///   kind = 'notification'  notificación nueva (payload: notification_id, tipo)
///   kind = 'message'       mensaje nuevo para mí (payload: conversation_id, remitente_id,
///                          nombre, preview); sirve para el aviso emergente dentro de la app
///   kind = 'games'         alguien de tu red (o tú) ha mejorado un resultado de pasatiempos
final class UserEvent {
  const UserEvent(this.kind, [this.payload = const {}]);

  static const games = 'games';

  /// El canal se ha vuelto a suscribir tras perder la conexión.
  static const resubscribed = 'resubscribed';

  /// Eventos que cambian chats, mensajes o notificaciones (los de pasatiempos no).
  bool get affectsInbox => kind != games;

  final String kind;
  final Map<String, dynamic> payload;
}

/// Canales privados de Realtime Broadcast (autorizados por RLS en realtime.messages).
abstract interface class RealtimeGateway {
  Stream<ConversationEvent> conversation(String conversationId);

  /// Canal personal `user:<id>`: avisos de no leídos, notificaciones y mensajes nuevos.
  Stream<UserEvent> userEvents(String userId);
}

/// Un único canal por tema, compartido por todos los que escuchan.
///
/// Antes cada pantalla o servicio que escuchaba `user:<id>` (contadores, avisos dentro de la
/// app, lista de chats) abría su propio canal con el mismo tema sobre el mismo socket. Realtime
/// (Phoenix) solo admite una suscripción por tema y socket: la nueva echaba a la anterior, que
/// se reconectaba y echaba a su vez a la otra. Se perdían avisos de mensajes y los contadores
/// no cuadraban. Ahora el canal se abre con el primer oyente y se cierra con el último.
class SharedTopics {
  final _topics = <String, Stream<Object?>>{};

  Stream<T> share<T>(String topic, Stream<T> Function() open) =>
      (_topics[topic] ??= open().asBroadcastStream(
        onCancel: (sub) {
          // Sin oyentes: se cierra el canal y la próxima escucha abre uno nuevo.
          _topics.remove(topic);
          unawaited(sub.cancel());
        },
      )).cast<T>();

  /// Temas abiertos ahora mismo (para tests).
  int get openCount => _topics.length;
}

class SupabaseRealtimeGateway implements RealtimeGateway {
  SupabaseRealtimeGateway(this._client);

  final SupabaseClient _client;
  final _shared = SharedTopics();

  @override
  Stream<ConversationEvent> conversation(String conversationId) =>
      _shared.share('conversation:$conversationId', () => _openConversation(conversationId));

  @override
  Stream<UserEvent> userEvents(String userId) =>
      _shared.share('user:$userId', () => _openUserEvents(userId));

  Stream<ConversationEvent> _openConversation(String conversationId) {
    late final RealtimeChannel channel;
    late final StreamController<ConversationEvent> controller;
    var wasSubscribed = false;
    controller = StreamController<ConversationEvent>(
      onListen: () {
        channel = _client
            .channel(
              'conversation:$conversationId',
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(
              event: 'message.created',
              callback: (payload) => controller.add(
                MessageCreated(
                  Message.fromJson(
                    Map<String, dynamic>.from(payload['payload'] as Map? ?? payload),
                  ),
                ),
              ),
            )
            .onBroadcast(
              event: 'message.read',
              callback: (payload) {
                final p = Map<String, dynamic>.from(payload['payload'] as Map? ?? payload);
                controller.add(
                  MessageRead(userId: p['user_id'] as String, messageId: p['message_id'] as String),
                );
              },
            )
            .subscribe((status, [error]) {
              if (status == RealtimeSubscribeStatus.subscribed) {
                if (wasSubscribed) controller.add(const Resubscribed());
                wasSubscribed = true;
              }
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }

  Stream<UserEvent> _openUserEvents(String userId) {
    late final RealtimeChannel channel;
    late final StreamController<UserEvent> controller;
    var wasSubscribed = false;
    Map<String, dynamic> body(Map<String, dynamic> p) =>
        Map<String, dynamic>.from(p['payload'] as Map? ?? p);
    controller = StreamController<UserEvent>(
      onListen: () {
        channel = _client
            .channel('user:$userId', opts: const RealtimeChannelConfig(private: true))
            .onBroadcast(
              event: 'conversation.updated',
              callback: (p) => controller.add(UserEvent('conversation', body(p))),
            )
            .onBroadcast(
              event: 'notification.created',
              callback: (p) => controller.add(UserEvent('notification', body(p))),
            )
            .onBroadcast(
              event: 'message.incoming',
              callback: (p) => controller.add(UserEvent('message', body(p))),
            )
            .onBroadcast(
              event: 'games.result',
              callback: (p) => controller.add(UserEvent(UserEvent.games, body(p))),
            )
            .subscribe((status, [error]) {
              // Tras una reconexión no llegan los avisos perdidos: se avisa para recargar.
              if (status == RealtimeSubscribeStatus.subscribed) {
                if (wasSubscribed) controller.add(const UserEvent(UserEvent.resubscribed));
                wasSubscribed = true;
              }
            });
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }
}
