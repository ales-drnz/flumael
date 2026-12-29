/// The part of the Discord Social SDK's C interface that Flumael uses.
///
/// The SDK is Discord's and is not in this repository: `hook/build.dart` puts
/// it in the build when it is in `discord_social_sdk/`. Without it every
/// function here throws an [ArgumentError] when it is first called.
@DefaultAsset('package:flumael/discord_partner_sdk')
library;

import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Every object of the SDK is a pointer it owns, held by the caller.
final class SdkObject extends Struct {
  external Pointer<Void> opaque;
}

/// A string and its length in bytes, with no zero at the end.
final class SdkString extends Struct {
  external Pointer<Uint8> ptr;
  @Size()
  external int size;

  String read() => size == 0 || ptr == nullptr
      ? ''
      : utf8.decode(ptr.asTypedList(size), allowMalformed: true);

  /// Reads a string the SDK made for the caller, and gives it back.
  String take() {
    final value = read();
    if (ptr != nullptr) sdkFree(ptr.cast());
    return value;
  }
}

/// Writes [value] in [arena], which owns it: the SDK copies what it is given.
Pointer<SdkString> sdkString(Arena arena, String value) {
  final bytes = utf8.encode(value);
  final data = arena<Uint8>(bytes.isEmpty ? 1 : bytes.length);
  data.asTypedList(bytes.length).setAll(0, bytes);
  return arena<SdkString>()
    ..ref.ptr = data
    ..ref.size = bytes.length;
}

typedef SdkResultCallback = Void Function(Pointer<SdkObject>, Pointer<Void>);
typedef SdkCodeCallback =
    Void Function(Pointer<SdkObject>, SdkString, SdkString, Pointer<Void>);
typedef SdkTokenCallback =
    Void Function(
      Pointer<SdkObject>,
      SdkString,
      SdkString,
      Int32,
      Int32,
      SdkString,
      Pointer<Void>,
    );
typedef SdkStatusCallback = Void Function(Int32, Int32, Int32, Pointer<Void>);
typedef SdkFree = Pointer<NativeFunction<Void Function(Pointer<Void>)>>;

@Native<Void Function(Pointer<Void>)>(symbol: 'Discord_Free')
external void sdkFree(Pointer<Void> ptr);

/// Runs the callbacks that are due, here and now: never a leaf call.
@Native<Void Function()>(symbol: 'Discord_RunCallbacks')
external void sdkRunCallbacks();

// The result of a request.

@Native<Bool Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ClientResult_Successful',
)
external bool resultSuccessful(Pointer<SdkObject> self);

@Native<Int32 Function(Pointer<SdkObject>)>(symbol: 'Discord_ClientResult_Type')
external int resultType(Pointer<SdkObject> self);

@Native<Int32 Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ClientResult_Status',
)
external int resultStatus(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_ClientResult_Error',
)
external void resultError(Pointer<SdkObject> self, Pointer<SdkString> out);

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_ClientResult_Drop')
external void resultDrop(Pointer<SdkObject> self);

// The client.

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Client_Init')
external void clientInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Client_Drop')
external void clientDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Uint64)>(
  symbol: 'Discord_Client_SetApplicationId',
)
external void clientSetApplicationId(Pointer<SdkObject> self, int id);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Pointer<SdkObject>,
    Pointer<NativeFunction<SdkResultCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_UpdateRichPresence')
external void clientUpdateRichPresence(
  Pointer<SdkObject> self,
  Pointer<SdkObject> activity,
  Pointer<NativeFunction<SdkResultCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_Client_ClearRichPresence',
)
external void clientClearRichPresence(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Client_Connect')
external void clientConnect(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Client_Disconnect')
external void clientDisconnect(Pointer<SdkObject> self);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Pointer<NativeFunction<SdkStatusCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_SetStatusChangedCallback')
external void clientSetStatusChangedCallback(
  Pointer<SdkObject> self,
  Pointer<NativeFunction<SdkStatusCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

// The account.

@Native<Void Function(Pointer<SdkString>)>(
  symbol: 'Discord_Client_GetDefaultPresenceScopes',
)
external void clientGetDefaultPresenceScopes(Pointer<SdkString> out);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_Client_CreateAuthorizationCodeVerifier',
)
external void clientCreateCodeVerifier(
  Pointer<SdkObject> self,
  Pointer<SdkObject> out,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationCodeVerifier_Challenge',
)
external void verifierChallenge(
  Pointer<SdkObject> self,
  Pointer<SdkObject> out,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_AuthorizationCodeVerifier_Verifier',
)
external void verifierVerifier(Pointer<SdkObject> self, Pointer<SdkString> out);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationCodeVerifier_Drop',
)
external void verifierDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationCodeChallenge_Drop',
)
external void challengeDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationArgs_Init',
)
external void argsInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationArgs_Drop',
)
external void argsDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Uint64)>(
  symbol: 'Discord_AuthorizationArgs_SetClientId',
)
external void argsSetClientId(Pointer<SdkObject> self, int id);

@Native<Void Function(Pointer<SdkObject>, SdkString)>(
  symbol: 'Discord_AuthorizationArgs_SetScopes',
)
external void argsSetScopes(Pointer<SdkObject> self, SdkString scopes);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_AuthorizationArgs_SetCodeChallenge',
)
external void argsSetCodeChallenge(
  Pointer<SdkObject> self,
  Pointer<SdkObject> challenge,
);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Pointer<SdkObject>,
    Pointer<NativeFunction<SdkCodeCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_Authorize')
external void clientAuthorize(
  Pointer<SdkObject> self,
  Pointer<SdkObject> args,
  Pointer<NativeFunction<SdkCodeCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_Client_AbortAuthorize',
)
external void clientAbortAuthorize(Pointer<SdkObject> self);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Uint64,
    SdkString,
    SdkString,
    SdkString,
    Pointer<NativeFunction<SdkTokenCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_GetToken')
external void clientGetToken(
  Pointer<SdkObject> self,
  int applicationId,
  SdkString code,
  SdkString verifier,
  SdkString redirectUri,
  Pointer<NativeFunction<SdkTokenCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Uint64,
    SdkString,
    Pointer<NativeFunction<SdkTokenCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_RefreshToken')
external void clientRefreshToken(
  Pointer<SdkObject> self,
  int applicationId,
  SdkString refreshToken,
  Pointer<NativeFunction<SdkTokenCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Uint64,
    SdkString,
    Pointer<NativeFunction<SdkResultCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_RevokeToken')
external void clientRevokeToken(
  Pointer<SdkObject> self,
  int applicationId,
  SdkString token,
  Pointer<NativeFunction<SdkResultCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

@Native<
  Void Function(
    Pointer<SdkObject>,
    Int32,
    SdkString,
    Pointer<NativeFunction<SdkResultCallback>>,
    SdkFree,
    Pointer<Void>,
  )
>(symbol: 'Discord_Client_UpdateToken')
external void clientUpdateToken(
  Pointer<SdkObject> self,
  int tokenType,
  SdkString token,
  Pointer<NativeFunction<SdkResultCallback>> callback,
  SdkFree free,
  Pointer<Void> userData,
);

// The activity.

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Activity_Init')
external void activityInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(symbol: 'Discord_Activity_Drop')
external void activityDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Int32)>(
  symbol: 'Discord_Activity_SetType',
)
external void activitySetType(Pointer<SdkObject> self, int type);

@Native<Void Function(Pointer<SdkObject>, Pointer<Int32>)>(
  symbol: 'Discord_Activity_SetStatusDisplayType',
)
external void activitySetStatusDisplayType(
  Pointer<SdkObject> self,
  Pointer<Int32> type,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_Activity_SetDetails',
)
external void activitySetDetails(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_Activity_SetState',
)
external void activitySetState(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_Activity_SetTimestamps',
)
external void activitySetTimestamps(
  Pointer<SdkObject> self,
  Pointer<SdkObject> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_Activity_SetAssets',
)
external void activitySetAssets(
  Pointer<SdkObject> self,
  Pointer<SdkObject> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkObject>)>(
  symbol: 'Discord_Activity_AddButton',
)
external void activityAddButton(
  Pointer<SdkObject> self,
  Pointer<SdkObject> button,
);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityTimestamps_Init',
)
external void timestampsInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityTimestamps_Drop',
)
external void timestampsDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Uint64)>(
  symbol: 'Discord_ActivityTimestamps_SetStart',
)
external void timestampsSetStart(Pointer<SdkObject> self, int ms);

@Native<Void Function(Pointer<SdkObject>, Uint64)>(
  symbol: 'Discord_ActivityTimestamps_SetEnd',
)
external void timestampsSetEnd(Pointer<SdkObject> self, int ms);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityAssets_Init',
)
external void assetsInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityAssets_Drop',
)
external void assetsDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_ActivityAssets_SetLargeImage',
)
external void assetsSetLargeImage(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_ActivityAssets_SetLargeText',
)
external void assetsSetLargeText(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_ActivityAssets_SetSmallImage',
)
external void assetsSetSmallImage(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>, Pointer<SdkString>)>(
  symbol: 'Discord_ActivityAssets_SetSmallText',
)
external void assetsSetSmallText(
  Pointer<SdkObject> self,
  Pointer<SdkString> value,
);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityButton_Init',
)
external void buttonInit(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>)>(
  symbol: 'Discord_ActivityButton_Drop',
)
external void buttonDrop(Pointer<SdkObject> self);

@Native<Void Function(Pointer<SdkObject>, SdkString)>(
  symbol: 'Discord_ActivityButton_SetLabel',
)
external void buttonSetLabel(Pointer<SdkObject> self, SdkString value);

@Native<Void Function(Pointer<SdkObject>, SdkString)>(
  symbol: 'Discord_ActivityButton_SetUrl',
)
external void buttonSetUrl(Pointer<SdkObject> self, SdkString value);
