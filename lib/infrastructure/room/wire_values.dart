/// Reading values out of what a peer sent: anything of the wrong type is
/// null, and a text is cut to its limit.
library;

int? wireInt(Object? v) =>
    v is int ? v : (v is num && v.isFinite ? v.round() : null);

/// [v] when it is a text with something in it.
String? wireText(Object? v) => v is String && v.isNotEmpty ? v : null;

/// Puts [value] under [key], unless it would be one more than [max]. Those
/// already there stay: a flood pushes nobody out.
bool keepBounded<K, V>(Map<K, V> into, K key, V value, {required int max}) {
  if (into.length >= max && !into.containsKey(key)) return false;
  into[key] = value;
  return true;
}

String clipText(String s, int max) => s.length <= max ? s : s.substring(0, max);
