/// "4:21", "1:04:21".
String formatDuration(Duration duration) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = duration.inMinutes.remainder(60);
  final seconds = two(duration.inSeconds.remainder(60));
  return duration.inHours > 0
      ? '${duration.inHours}:${two(minutes)}:$seconds'
      : '$minutes:$seconds';
}
