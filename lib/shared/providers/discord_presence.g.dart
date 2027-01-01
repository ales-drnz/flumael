// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'discord_presence.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The one presence of the app.

@ProviderFor(discordPresenceService)
final discordPresenceServiceProvider = DiscordPresenceServiceProvider._();

/// The one presence of the app.

final class DiscordPresenceServiceProvider
    extends
        $FunctionalProvider<
          DiscordPresenceService,
          DiscordPresenceService,
          DiscordPresenceService
        >
    with $Provider<DiscordPresenceService> {
  /// The one presence of the app.
  DiscordPresenceServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discordPresenceServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discordPresenceServiceHash();

  @$internal
  @override
  $ProviderElement<DiscordPresenceService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DiscordPresenceService create(Ref ref) {
    return discordPresenceService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiscordPresenceService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiscordPresenceService>(value),
    );
  }
}

String _$discordPresenceServiceHash() =>
    r'180e30ae1516917d51203d6f08aca56019533f60';

/// Whether an account is linked, for the settings.

@ProviderFor(DiscordLinkState)
final discordLinkStateProvider = DiscordLinkStateProvider._();

/// Whether an account is linked, for the settings.
final class DiscordLinkStateProvider
    extends $NotifierProvider<DiscordLinkState, DiscordLink> {
  /// Whether an account is linked, for the settings.
  DiscordLinkStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discordLinkStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discordLinkStateHash();

  @$internal
  @override
  DiscordLinkState create() => DiscordLinkState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiscordLink value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiscordLink>(value),
    );
  }
}

String _$discordLinkStateHash() => r'9e6d282c178f39465946b27c046629407a7692e2';

/// Whether an account is linked, for the settings.

abstract class _$DiscordLinkState extends $Notifier<DiscordLink> {
  DiscordLink build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DiscordLink, DiscordLink>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DiscordLink, DiscordLink>,
              DiscordLink,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The two Discord switches in Settings → Sharing, over SharedPreferences.

@ProviderFor(DiscordSettingsController)
final discordSettingsControllerProvider = DiscordSettingsControllerProvider._();

/// The two Discord switches in Settings → Sharing, over SharedPreferences.
final class DiscordSettingsControllerProvider
    extends $NotifierProvider<DiscordSettingsController, DiscordSettings> {
  /// The two Discord switches in Settings → Sharing, over SharedPreferences.
  DiscordSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discordSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discordSettingsControllerHash();

  @$internal
  @override
  DiscordSettingsController create() => DiscordSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiscordSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiscordSettings>(value),
    );
  }
}

String _$discordSettingsControllerHash() =>
    r'e6adb4f0ea2e21d077876148808bf7dc8914dff4';

/// The two Discord switches in Settings → Sharing, over SharedPreferences.

abstract class _$DiscordSettingsController extends $Notifier<DiscordSettings> {
  DiscordSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DiscordSettings, DiscordSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DiscordSettings, DiscordSettings>,
              DiscordSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
