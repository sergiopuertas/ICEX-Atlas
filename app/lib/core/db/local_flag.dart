import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/providers.dart';

/// Preferencia de interfaz guardada en el dispositivo (sí/no), con clave propia en la tabla
/// `cached_pages`. Se borra al cerrar sesión con el resto de datos locales.
///
/// Sirve para avisos o bloques que la persona descarta («no me lo vuelvas a enseñar») sin
/// tener que crear un notifier nuevo para cada uno.
class LocalFlag extends AsyncNotifier<bool> {
  LocalFlag(this.key);

  final String key;

  @override
  Future<bool> build() async {
    final db = ref.watch(appDatabaseProvider);
    final row = await (db.select(
      db.cachedPages,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row != null;
  }

  Future<void> set({required bool value}) async {
    state = AsyncData(value);
    final db = ref.read(appDatabaseProvider);
    if (!value) {
      await (db.delete(db.cachedPages)..where((t) => t.key.equals(key))).go();
      return;
    }
    await db
        .into(db.cachedPages)
        .insertOnConflictUpdate(
          CachedPagesCompanion(
            key: Value(key),
            json: const Value('true'),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }
}

/// Bandera local por clave (p. ej. `ui:highlights-hidden`).
// ignore: specify_nonobvious_property_types (tipo interno de Riverpod)
final localFlagProvider = AsyncNotifierProvider.family<LocalFlag, bool, String>(LocalFlag.new);

/// Claves de [localFlagProvider] usadas en la app.
abstract final class LocalFlags {
  /// «Destacado en la comunidad» oculto en Inicio.
  static const highlightsHidden = 'ui:highlights-hidden';
}
