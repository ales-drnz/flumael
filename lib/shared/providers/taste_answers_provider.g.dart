// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'taste_answers_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the listener said they like on their own server, asked by the first
/// run and again from the settings. The suggestions are made from it until
/// there are listens to go by.

@ProviderFor(TasteAnswersController)
final tasteAnswersControllerProvider = TasteAnswersControllerProvider._();

/// What the listener said they like on their own server, asked by the first
/// run and again from the settings. The suggestions are made from it until
/// there are listens to go by.
final class TasteAnswersControllerProvider
    extends $AsyncNotifierProvider<TasteAnswersController, TasteAnswers> {
  /// What the listener said they like on their own server, asked by the first
  /// run and again from the settings. The suggestions are made from it until
  /// there are listens to go by.
  TasteAnswersControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasteAnswersControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasteAnswersControllerHash();

  @$internal
  @override
  TasteAnswersController create() => TasteAnswersController();
}

String _$tasteAnswersControllerHash() =>
    r'c532a016d72ed181e6e708a0e5dc60f1cb1625d1';

/// What the listener said they like on their own server, asked by the first
/// run and again from the settings. The suggestions are made from it until
/// there are listens to go by.

abstract class _$TasteAnswersController extends $AsyncNotifier<TasteAnswers> {
  FutureOr<TasteAnswers> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<TasteAnswers>, TasteAnswers>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<TasteAnswers>, TasteAnswers>,
              AsyncValue<TasteAnswers>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
