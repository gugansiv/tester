class Lyric {
  final Duration timestamp;
  final String text;

  Lyric({
    required this.timestamp,
    required this.text,
  });

  @override
  String toString() => '[$timestamp] $text';
}
