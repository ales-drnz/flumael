/// The stored session is no longer valid and there is no password to sign in
/// again with: the user has to type it.
class SignInRequired implements Exception {
  const SignInRequired();

  @override
  String toString() => 'SignInRequired';
}
