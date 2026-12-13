// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Pestaña elegida en Inicio: «General» (toda la comunidad) por defecto.

@ProviderFor(FeedScopeSelection)
final feedScopeSelectionProvider = FeedScopeSelectionProvider._();

/// Pestaña elegida en Inicio: «General» (toda la comunidad) por defecto.
final class FeedScopeSelectionProvider
    extends $NotifierProvider<FeedScopeSelection, FeedScope> {
  /// Pestaña elegida en Inicio: «General» (toda la comunidad) por defecto.
  FeedScopeSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'feedScopeSelectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$feedScopeSelectionHash();

  @$internal
  @override
  FeedScopeSelection create() => FeedScopeSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FeedScope value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FeedScope>(value),
    );
  }
}

String _$feedScopeSelectionHash() =>
    r'ecfead63c4440bd3deaef41d61bbbb3fc705ee50';

/// Pestaña elegida en Inicio: «General» (toda la comunidad) por defecto.

abstract class _$FeedScopeSelection extends $Notifier<FeedScope> {
  FeedScope build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FeedScope, FeedScope>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FeedScope, FeedScope>,
              FeedScope,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
/// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
/// cambiar de usuario.

@ProviderFor(FeedController)
final feedControllerProvider = FeedControllerFamily._();

/// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
/// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
/// cambiar de usuario.
final class FeedControllerProvider
    extends $AsyncNotifierProvider<FeedController, FeedState> {
  /// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
  /// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
  /// cambiar de usuario.
  FeedControllerProvider._({
    required FeedControllerFamily super.from,
    required FeedScope super.argument,
  }) : super(
         retry: null,
         name: r'feedControllerProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$feedControllerHash();

  @override
  String toString() {
    return r'feedControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  FeedController create() => FeedController();

  @override
  bool operator ==(Object other) {
    return other is FeedControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$feedControllerHash() => r'b619cd3b3dcf68eca62c837f94f4f5bf562c320c';

/// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
/// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
/// cambiar de usuario.

final class FeedControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          FeedController,
          AsyncValue<FeedState>,
          FeedState,
          FutureOr<FeedState>,
          FeedScope
        > {
  FeedControllerFamily._()
    : super(
        retry: null,
        name: r'feedControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
  /// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
  /// cambiar de usuario.

  FeedControllerProvider call(FeedScope scope) =>
      FeedControllerProvider._(argument: scope, from: this);

  @override
  String toString() => r'feedControllerProvider';
}

/// Feed de Inicio, uno por pestaña. Se mantiene vivo mientras dura la sesión (no se recarga ni
/// pierde la paginación al cambiar de pestaña, como en LinkedIn o Instagram) y se descarta al
/// cambiar de usuario.

abstract class _$FeedController extends $AsyncNotifier<FeedState> {
  late final _$args = ref.$arg as FeedScope;
  FeedScope get scope => _$args;

  FutureOr<FeedState> build(FeedScope scope);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<FeedState>, FeedState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<FeedState>, FeedState>,
              AsyncValue<FeedState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// «Destacado en la comunidad» (posts de gente a la que aún no sigues).

@ProviderFor(communityHighlights)
final communityHighlightsProvider = CommunityHighlightsProvider._();

/// «Destacado en la comunidad» (posts de gente a la que aún no sigues).

final class CommunityHighlightsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Post>>,
          List<Post>,
          FutureOr<List<Post>>
        >
    with $FutureModifier<List<Post>>, $FutureProvider<List<Post>> {
  /// «Destacado en la comunidad» (posts de gente a la que aún no sigues).
  CommunityHighlightsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'communityHighlightsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$communityHighlightsHash();

  @$internal
  @override
  $FutureProviderElement<List<Post>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Post>> create(Ref ref) {
    return communityHighlights(ref);
  }
}

String _$communityHighlightsHash() =>
    r'5748f35c5409973cbe80357baf109d1026442b54';

@ProviderFor(communityStats)
final communityStatsProvider = CommunityStatsProvider._();

final class CommunityStatsProvider
    extends
        $FunctionalProvider<
          AsyncValue<CommunityStats>,
          CommunityStats,
          FutureOr<CommunityStats>
        >
    with $FutureModifier<CommunityStats>, $FutureProvider<CommunityStats> {
  CommunityStatsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'communityStatsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$communityStatsHash();

  @$internal
  @override
  $FutureProviderElement<CommunityStats> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CommunityStats> create(Ref ref) {
    return communityStats(ref);
  }
}

String _$communityStatsHash() => r'0a37e2243639994e3060e0c5d65009c12d1d7a28';

@ProviderFor(Suggestions)
final suggestionsProvider = SuggestionsProvider._();

final class SuggestionsProvider
    extends $AsyncNotifierProvider<Suggestions, List<ProfileCard>> {
  SuggestionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'suggestionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$suggestionsHash();

  @$internal
  @override
  Suggestions create() => Suggestions();
}

String _$suggestionsHash() => r'49da1ba612af28b49a25b60a70f297529d698e48';

abstract class _$Suggestions extends $AsyncNotifier<List<ProfileCard>> {
  FutureOr<List<ProfileCard>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ProfileCard>>, List<ProfileCard>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ProfileCard>>, List<ProfileCard>>,
              AsyncValue<List<ProfileCard>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(NewsController)
final newsControllerProvider = NewsControllerProvider._();

final class NewsControllerProvider
    extends $AsyncNotifierProvider<NewsController, FeedState> {
  NewsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'newsControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$newsControllerHash();

  @$internal
  @override
  NewsController create() => NewsController();
}

String _$newsControllerHash() => r'3c08d90b7e846be1697d33820a1a411a7a66a724';

abstract class _$NewsController extends $AsyncNotifier<FeedState> {
  FutureOr<FeedState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<FeedState>, FeedState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<FeedState>, FeedState>,
              AsyncValue<FeedState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
