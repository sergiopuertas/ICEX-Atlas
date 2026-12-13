import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/features/feed/application/post_interactions.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';

import '../helpers/fakes.dart';

class _RecordingSounds implements UiSounds {
  final played = <UiSound>[];

  @override
  void play(UiSound sound) => played.add(sound);
}

void main() {
  test('En los tests no hay plugin de audio: el proveedor es silencioso', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(uiSoundsProvider), isA<SilentUiSounds>());
  });

  test('Recomendar suena; quitar la recomendación no. Apuntarse suena', () async {
    final sounds = _RecordingSounds();
    final c = ProviderContainer(
      overrides: [
        sessionUserIdProvider.overrideWithValue('u-1'),
        uiSoundsProvider.overrideWithValue(sounds),
        apiClientProvider.overrideWithValue(
          FakeApiClient({
            'recommend': (_) => {'recomendado': true, 'recomendaciones_count': 77},
            'unrecommend': (_) => {'recomendado': false, 'recomendaciones_count': 76},
            'signup_post': (_) => {
              ...postJson(tipo: 'evento'),
              'inscripcion': true,
              'inscrito': true,
            },
          }),
        ),
      ],
    );
    addTearDown(c.dispose);
    final post = Post.fromJson(postJson());
    final n = c.read(postOverridesProvider.notifier);
    await n.toggleRecommend(post);
    expect(sounds.played, [UiSound.like]);
    await n.toggleRecommend(post);
    expect(sounds.played, [UiSound.like]);
    await n.toggleSignup(Post.fromJson({...postJson(tipo: 'evento'), 'inscripcion': true}));
    expect(sounds.played.last, UiSound.success);
  });
}
