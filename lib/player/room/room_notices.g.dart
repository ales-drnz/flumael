// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_notices.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The latest [RoomNotice], for a listener in the shell to show.

@ProviderFor(RoomNotices)
final roomNoticesProvider = RoomNoticesProvider._();

/// The latest [RoomNotice], for a listener in the shell to show.
final class RoomNoticesProvider
    extends $NotifierProvider<RoomNotices, RoomNotice?> {
  /// The latest [RoomNotice], for a listener in the shell to show.
  RoomNoticesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomNoticesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomNoticesHash();

  @$internal
  @override
  RoomNotices create() => RoomNotices();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RoomNotice? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RoomNotice?>(value),
    );
  }
}

String _$roomNoticesHash() => r'21603cb39861e539d3a8ea5b7e462eff7c1486b5';

/// The latest [RoomNotice], for a listener in the shell to show.

abstract class _$RoomNotices extends $Notifier<RoomNotice?> {
  RoomNotice? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RoomNotice?, RoomNotice?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RoomNotice?, RoomNotice?>,
              RoomNotice?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The room the user asked to go back in, for the player's room page to knock
/// at.

@ProviderFor(RoomRejoin)
final roomRejoinProvider = RoomRejoinProvider._();

/// The room the user asked to go back in, for the player's room page to knock
/// at.
final class RoomRejoinProvider
    extends $NotifierProvider<RoomRejoin, RoomWayBack?> {
  /// The room the user asked to go back in, for the player's room page to knock
  /// at.
  RoomRejoinProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomRejoinProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomRejoinHash();

  @$internal
  @override
  RoomRejoin create() => RoomRejoin();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RoomWayBack? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RoomWayBack?>(value),
    );
  }
}

String _$roomRejoinHash() => r'c3595eae091833282f968b14d02b2616caefed9b';

/// The room the user asked to go back in, for the player's room page to knock
/// at.

abstract class _$RoomRejoin extends $Notifier<RoomWayBack?> {
  RoomWayBack? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RoomWayBack?, RoomWayBack?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RoomWayBack?, RoomWayBack?>,
              RoomWayBack?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The invite link the app was opened with, for the player's room page to put
/// in its field.

@ProviderFor(RoomLink)
final roomLinkProvider = RoomLinkProvider._();

/// The invite link the app was opened with, for the player's room page to put
/// in its field.
final class RoomLinkProvider extends $NotifierProvider<RoomLink, String?> {
  /// The invite link the app was opened with, for the player's room page to put
  /// in its field.
  RoomLinkProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomLinkProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomLinkHash();

  @$internal
  @override
  RoomLink create() => RoomLink();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$roomLinkHash() => r'a94009b868935cd1b4fdfb9979069be28c656a35';

/// The invite link the app was opened with, for the player's room page to put
/// in its field.

abstract class _$RoomLink extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
