import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/social/application/follow_sync.dart';

import '../helpers/fakes.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('un doble toque en «Seguir» manda una sola petición', () async {
    final api = FakeApiClient({
      'me': (_) => meJson(),
      'follow': (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return {'is_following': true, 'seguidores_count': 1};
      },
      'unfollow': (_) => {'is_following': false, 'seguidores_count': 0},
    });
    final c = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authGatewayProvider.overrideWithValue(FakeAuthGateway(currentUserId: 'u-1')),
        realtimeGatewayProvider.overrideWithValue(FakeRealtime()),
        appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
      ],
    );
    addTearDown(c.dispose);
    c.read(sessionControllerProvider);
    final sync = c.read(followSyncProvider.notifier);
    final first = sync.setFollowing('u-2', follow: true);
    final second = await sync.setFollowing('u-2', follow: false);
    expect(second, isNull, reason: 'ignorado mientras la primera está en curso');
    await first;
    expect(api.calls.where((x) => x.name == 'follow'), hasLength(1));
    expect(api.calls.where((x) => x.name == 'unfollow'), isEmpty);
    expect(c.read(followSyncProvider)['u-2'], isTrue);
  });
}
