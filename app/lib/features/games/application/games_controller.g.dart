// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'games_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
/// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
/// los resultados, que se envían en cuanto vuelve la red.
///
/// Se pone al día solo: al volver a la app y a medianoche de Madrid (el día del servidor).
/// Antes la carga era única y, con la app abierta en segundo plano, seguían los juegos de
/// días anteriores hasta tocar «actualizar» (y el servidor ya no aceptaba sus resultados).

@ProviderFor(GamesController)
final gamesControllerProvider = GamesControllerProvider._();

/// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
/// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
/// los resultados, que se envían en cuanto vuelve la red.
///
/// Se pone al día solo: al volver a la app y a medianoche de Madrid (el día del servidor).
/// Antes la carga era única y, con la app abierta en segundo plano, seguían los juegos de
/// días anteriores hasta tocar «actualizar» (y el servidor ya no aceptaba sus resultados).
final class GamesControllerProvider
    extends $AsyncNotifierProvider<GamesController, DailyGames> {
  /// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
  /// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
  /// los resultados, que se envían en cuanto vuelve la red.
  ///
  /// Se pone al día solo: al volver a la app y a medianoche de Madrid (el día del servidor).
  /// Antes la carga era única y, con la app abierta en segundo plano, seguían los juegos de
  /// días anteriores hasta tocar «actualizar» (y el servidor ya no aceptaba sus resultados).
  GamesControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gamesControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gamesControllerHash();

  @$internal
  @override
  GamesController create() => GamesController();
}

String _$gamesControllerHash() => r'aeb94aadbb41ef1c9f624b408fff801c4382feee';

/// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
/// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
/// los resultados, que se envían en cuanto vuelve la red.
///
/// Se pone al día solo: al volver a la app y a medianoche de Madrid (el día del servidor).
/// Antes la carga era única y, con la app abierta en segundo plano, seguían los juegos de
/// días anteriores hasta tocar «actualizar» (y el servidor ya no aceptaba sus resultados).

abstract class _$GamesController extends $AsyncNotifier<DailyGames> {
  FutureOr<DailyGames> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<DailyGames>, DailyGames>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<DailyGames>, DailyGames>,
              AsyncValue<DailyGames>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
/// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.

@ProviderFor(gamesLeaderboard)
final gamesLeaderboardProvider = GamesLeaderboardFamily._();

/// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
/// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.

final class GamesLeaderboardProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LeaderboardEntry>>,
          List<LeaderboardEntry>,
          FutureOr<List<LeaderboardEntry>>
        >
    with
        $FutureModifier<List<LeaderboardEntry>>,
        $FutureProvider<List<LeaderboardEntry>> {
  /// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
  /// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.
  GamesLeaderboardProvider._({
    required GamesLeaderboardFamily super.from,
    required (GameKind?, LeaderboardPeriod) super.argument,
  }) : super(
         retry: null,
         name: r'gamesLeaderboardProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$gamesLeaderboardHash();

  @override
  String toString() {
    return r'gamesLeaderboardProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<LeaderboardEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LeaderboardEntry>> create(Ref ref) {
    final argument = this.argument as (GameKind?, LeaderboardPeriod);
    return gamesLeaderboard(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is GamesLeaderboardProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$gamesLeaderboardHash() => r'5e982f4c61292bdb2ab0cc9cdb4cd87817f91d4a';

/// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
/// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.

final class GamesLeaderboardFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<LeaderboardEntry>>,
          (GameKind?, LeaderboardPeriod)
        > {
  GamesLeaderboardFamily._()
    : super(
        retry: null,
        name: r'gamesLeaderboardProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
  /// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.

  GamesLeaderboardProvider call(GameKind? kind, LeaderboardPeriod period) =>
      GamesLeaderboardProvider._(argument: (kind, period), from: this);

  @override
  String toString() => r'gamesLeaderboardProvider';
}
