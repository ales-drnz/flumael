import 'package:flumael/infrastructure/storage/app_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the keychain is read with the phone locked, and never leaves it', () {
    final ios = appSecureStorage.iOptions.toMap();
    expect(ios['accessibility'], 'first_unlock');
    expect(ios['synchronizable'], 'false');
  });

  test('a build from source can use the one of a Mac', () {
    final macos = appSecureStorage.mOptions.toMap();
    expect(macos['usesDataProtectionKeychain'], 'false');
  });
}
