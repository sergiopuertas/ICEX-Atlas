import 'package:icex_atlas/core/api/api_client.dart';
import 'package:icex_atlas/features/orientador/domain/orientador.dart';

class OrientadorRepository {
  const OrientadorRepository(this._api);

  final ApiClient _api;

  /// Edge Function `orientador` (IA con proveedor intercambiable y límite diario).
  Future<OrientadorResult> ask(OrientadorQuery query) async => OrientadorResult.fromJson(
    query,
    await _api.invokeFunction('orientador', body: query.toJson()),
  );

  /// Chat libre: se manda la conversación (los últimos turnos) y el contexto del perfil.
  Future<OrientadorChatMessage> chat(
    List<OrientadorChatMessage> conversation, {
    OrientadorQuery? context,
  }) async => OrientadorChatMessage.fromJson(
    await _api.invokeFunction(
      'orientador',
      body: {
        'modo': 'chat',
        'mensajes': [
          for (final m
              in conversation.length > 12
                  ? conversation.sublist(conversation.length - 12)
                  : conversation)
            m.toJson(),
        ],
        if (context != null) ...{
          'fase': context.fase.code,
          'pais': context.pais,
          'sector': context.sector,
        },
      },
    ),
  );
}
