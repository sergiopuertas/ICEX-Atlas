import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/db/app_database.dart';

/// La base local de la versión anterior (sin respuestas) se actualiza sin perder lo pendiente.
void main() {
  test('v1 → v2: añade la cita a la cola y a la caché y conserva los mensajes', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          // Esquema tal y como lo creaba la versión 1 de la app.
          raw
            ..execute('''
              CREATE TABLE outbox_messages (id TEXT NOT NULL PRIMARY KEY, conversation_id TEXT NULL,
                to_user_id TEXT NULL, cuerpo TEXT NOT NULL, categoria TEXT NULL,
                status TEXT NOT NULL DEFAULT 'enviando', attempts INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL)''')
            ..execute('''
              CREATE TABLE cached_messages (id TEXT NOT NULL PRIMARY KEY, conversation_id TEXT NOT NULL,
                remitente_id TEXT NOT NULL, cuerpo TEXT NOT NULL, created_at INTEGER NOT NULL)''')
            ..execute('CREATE INDEX cached_messages_conv ON cached_messages (conversation_id, id)')
            ..execute('''
              CREATE TABLE cached_pages ("key" TEXT NOT NULL PRIMARY KEY, json TEXT NOT NULL,
                updated_at INTEGER NOT NULL)''')
            ..execute(
              "INSERT INTO outbox_messages (id, conversation_id, cuerpo, created_at) VALUES ('m-1', 'c-1', 'Hola', 0)",
            )
            ..execute("INSERT INTO cached_messages VALUES ('m-0', 'c-1', 'u-2', '¿Qué tal?', 0)")
            ..execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(db.close);

    final pending = await db.select(db.outboxMessages).getSingle();
    expect(pending.cuerpo, 'Hola');
    expect(pending.respuesta, isNull);
    final cached = await db.select(db.cachedMessages).getSingle();
    expect(cached.respuesta, isNull);

    await db
        .into(db.cachedMessages)
        .insert(
          CachedMessagesCompanion.insert(
            id: 'm-2',
            conversationId: 'c-1',
            remitenteId: 'u-1',
            cuerpo: 'Bien',
            createdAt: DateTime(2026),
            respuesta: const Value('{"id":"m-0"}'),
          ),
        );
    expect(await db.select(db.cachedMessages).get(), hasLength(2));
  });
}
