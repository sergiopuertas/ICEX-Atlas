// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orientador_chat_page.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Conversación libre con el Orientador. Se conserva mientras dure la sesión (se puede salir y
/// volver); al cambiar de socio empieza de cero.

@ProviderFor(OrientadorChatController)
final orientadorChatControllerProvider = OrientadorChatControllerProvider._();

/// Conversación libre con el Orientador. Se conserva mientras dure la sesión (se puede salir y
/// volver); al cambiar de socio empieza de cero.
final class OrientadorChatControllerProvider
    extends $NotifierProvider<OrientadorChatController, OrientadorChatState> {
  /// Conversación libre con el Orientador. Se conserva mientras dure la sesión (se puede salir y
  /// volver); al cambiar de socio empieza de cero.
  OrientadorChatControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'orientadorChatControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$orientadorChatControllerHash();

  @$internal
  @override
  OrientadorChatController create() => OrientadorChatController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrientadorChatState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrientadorChatState>(value),
    );
  }
}

String _$orientadorChatControllerHash() =>
    r'5c2d2bff82025d8481545f73c83ec28a2ae3955c';

/// Conversación libre con el Orientador. Se conserva mientras dure la sesión (se puede salir y
/// volver); al cambiar de socio empieza de cero.

abstract class _$OrientadorChatController
    extends $Notifier<OrientadorChatState> {
  OrientadorChatState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OrientadorChatState, OrientadorChatState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OrientadorChatState, OrientadorChatState>,
              OrientadorChatState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
