// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_notifications.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The system's notifications. Overridden in tests with a fake.

@ProviderFor(notificationBackend)
final notificationBackendProvider = NotificationBackendProvider._();

/// The system's notifications. Overridden in tests with a fake.

final class NotificationBackendProvider
    extends
        $FunctionalProvider<
          NotificationBackend,
          NotificationBackend,
          NotificationBackend
        >
    with $Provider<NotificationBackend> {
  /// The system's notifications. Overridden in tests with a fake.
  NotificationBackendProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notificationBackendProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notificationBackendHash();

  @$internal
  @override
  $ProviderElement<NotificationBackend> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NotificationBackend create(Ref ref) {
    return notificationBackend(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationBackend value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationBackend>(value),
    );
  }
}

String _$notificationBackendHash() =>
    r'79040b9bbb7bf9910e8160fb85f6a8b49c02d421';

/// The app's notifications: the settings (Settings → Sharing), the
/// rule that decides whether one is shown, and the way back from a tap.
///
/// **A notification is shown only while Flumael is not in the foreground**
/// — in front of the app the same event is
/// already on screen (its sheet, its row). So [notify] can be called for
/// every event; it decides. The app reports the foreground with
/// [setForeground] (`NotificationEvents`, from the lifecycle).

@ProviderFor(AppNotifications)
final appNotificationsProvider = AppNotificationsProvider._();

/// The app's notifications: the settings (Settings → Sharing), the
/// rule that decides whether one is shown, and the way back from a tap.
///
/// **A notification is shown only while Flumael is not in the foreground**
/// — in front of the app the same event is
/// already on screen (its sheet, its row). So [notify] can be called for
/// every event; it decides. The app reports the foreground with
/// [setForeground] (`NotificationEvents`, from the lifecycle).
final class AppNotificationsProvider
    extends $NotifierProvider<AppNotifications, NotificationsState> {
  /// The app's notifications: the settings (Settings → Sharing), the
  /// rule that decides whether one is shown, and the way back from a tap.
  ///
  /// **A notification is shown only while Flumael is not in the foreground**
  /// — in front of the app the same event is
  /// already on screen (its sheet, its row). So [notify] can be called for
  /// every event; it decides. The app reports the foreground with
  /// [setForeground] (`NotificationEvents`, from the lifecycle).
  AppNotificationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appNotificationsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appNotificationsHash();

  @$internal
  @override
  AppNotifications create() => AppNotifications();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationsState>(value),
    );
  }
}

String _$appNotificationsHash() => r'c13f5c8a21351ffbff85278877e3e23535a8fe42';

/// The app's notifications: the settings (Settings → Sharing), the
/// rule that decides whether one is shown, and the way back from a tap.
///
/// **A notification is shown only while Flumael is not in the foreground**
/// — in front of the app the same event is
/// already on screen (its sheet, its row). So [notify] can be called for
/// every event; it decides. The app reports the foreground with
/// [setForeground] (`NotificationEvents`, from the lifecycle).

abstract class _$AppNotifications extends $Notifier<NotificationsState> {
  NotificationsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<NotificationsState, NotificationsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<NotificationsState, NotificationsState>,
              NotificationsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
