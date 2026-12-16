import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/providers.dart';

/// Sonidos cortos de la interfaz (generados para la app, sin licencias de terceros, con
/// `scripts/brand/generate_ui_sounds.py`): timbre suave tipo marimba, notas medias y nivel bajo.
enum UiSound {
  /// Mensaje enviado.
  send('send.wav'),

  /// Recomendar una publicación.
  like('like.wav'),

  /// Acción confirmada: apuntarse, publicar, solicitud enviada o aceptada.
  success('success.wav'),

  /// Pasatiempo resuelto.
  win('win.wav'),

  /// Pasatiempo terminado sin resolver.
  finish('finish.wav'),

  /// Mensaje o aviso recibido con la app abierta.
  notify('notify.wav');

  const UiSound(this.file);

  final String file;
}

/// Reproduce [UiSound]. Interfaz para poder sustituirla en tests.
abstract interface class UiSounds {
  void play(UiSound sound);
}

/// No suena (tests y plataformas sin audio).
class SilentUiSounds implements UiSounds {
  const SilentUiSounds();

  @override
  void play(UiSound sound) {}
}

/// Implementación con audioplayers.
///
/// Contexto de audio «de interfaz»: en iOS categoría *ambient* (respeta el interruptor de
/// silencio y se mezcla con la música que esté sonando) y en Android uso *sonification* sin
/// pedir el foco de audio (no pausa Spotify ni un podcast).
class AudioUiSounds implements UiSounds {
  AudioUiSounds(this._enabled);

  final bool Function() _enabled;
  final _players = <UiSound, AudioPlayer>{};
  Future<void>? _setup;

  static final _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.assistanceSonification,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  Future<void> _init() async {
    await AudioPlayer.global.setAudioContext(_context);
  }

  @override
  void play(UiSound sound) {
    if (!_enabled()) return;
    unawaited(_play(sound));
  }

  Future<void> _play(UiSound sound) async {
    try {
      await (_setup ??= _init());
      final p = _players[sound] ??= AudioPlayer();
      await p.setReleaseMode(ReleaseMode.stop);
      await p.stop();
      await p.play(AssetSource('sounds/${sound.file}'), mode: PlayerMode.lowLatency, volume: 0.6);
    } on Object catch (e) {
      // Un sonido que falla nunca debe romper la acción que lo dispara.
      debugPrint('UiSounds: $e');
    }
  }

  void dispose() {
    for (final p in _players.values) {
      unawaited(p.dispose());
    }
  }
}

/// Preferencia «Sonidos» (en el dispositivo; activados por defecto).
class UiSoundsEnabled extends AsyncNotifier<bool> {
  static const _key = 'ui:sounds-off';

  @override
  Future<bool> build() async {
    final db = ref.watch(appDatabaseProvider);
    final row = await (db.select(
      db.cachedPages,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    return row == null;
  }

  Future<void> set({required bool enabled}) async {
    state = AsyncData(enabled);
    final db = ref.read(appDatabaseProvider);
    if (enabled) {
      await (db.delete(db.cachedPages)..where((t) => t.key.equals(_key))).go();
    } else {
      await db
          .into(db.cachedPages)
          .insertOnConflictUpdate(
            CachedPagesCompanion(
              key: const Value(_key),
              json: const Value('true'),
              updatedAt: Value(DateTime.now()),
            ),
          );
    }
  }
}

final uiSoundsEnabledProvider = AsyncNotifierProvider<UiSoundsEnabled, bool>(UiSoundsEnabled.new);

/// En los tests de Flutter no hay plugin de audio: suena en silencio.
final uiSoundsProvider = Provider<UiSounds>((ref) {
  if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return const SilentUiSounds();
  // Carga la preferencia ya, para que el primer sonido tras abrir la app la respete.
  ref.listen(uiSoundsEnabledProvider, (_, _) {});
  final sounds = AudioUiSounds(() => ref.read(uiSoundsEnabledProvider).value ?? true);
  ref.onDispose(sounds.dispose);
  return sounds;
});
