/// Why an address was not added to a server.
enum AddressProblem {
  /// Something else answers there, or another server.
  otherServer,

  /// Nothing answers there.
  noAnswer,

  /// The server does not answer at the addresses it has, so nobody can tell
  /// whether this is the same one.
  notCompared,
}

/// An address was not added to a server, because of [problem].
class AddressRefused implements Exception {
  const AddressRefused(this.problem);

  final AddressProblem problem;

  @override
  String toString() => 'AddressRefused(${problem.name})';
}
