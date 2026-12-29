/// What became of the reports of each play, for `LatePlays.heardOf`: the
/// reports themselves only say it to the log.
class PlayReports {
  final Map<String, List<Future<bool>>> _plays = {};

  /// A play of [itemId] begins with [report]: true once the server took it.
  Future<void> begin(String itemId, Future<bool> report) {
    // Again, for a repeated track: the play before was asked about already.
    _plays.remove(itemId);
    while (_plays.length >= 64) {
      _plays.remove(_plays.keys.first);
    }
    _plays[itemId] = [report];
    return report;
  }

  /// One more [report] of the same play that has to arrive.
  Future<void> add(String itemId, Future<bool> report) {
    _plays[itemId]?.add(report);
    return report;
  }

  /// Whether every report of the last play of [itemId] arrived. False with
  /// none: the server was not told at all.
  Future<bool> heardOf(String itemId) async {
    final reports = _plays.remove(itemId);
    if (reports == null) return false;
    return !(await Future.wait(reports)).contains(false);
  }
}
