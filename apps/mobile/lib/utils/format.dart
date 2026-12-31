/// Formatting of times, minutes and numbers, one function per format (the foundations rule: no screen formats on its own).
abstract final class OcFormat {
  /// "20:14": a message time (24-hour, as in the design)
  static String time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

  /// a message time from the API's milliseconds
  static String timeMs(int ms) => time(DateTime.fromMillisecondsSinceEpoch(ms));

  /// "22/12/2026"
  static String date(DateTime t) => '${t.day}/${t.month}/${t.year}';

  /// "22/12/2026 09:30"
  static String dateTime(DateTime t) => '${date(t)} ${time(t)}';

  /// "67'" or "45+2'": the match minute
  static String minute(int minute, [int? added]) => added != null && added > 0 ? "$minute+$added'" : "$minute'";

  /// "240 KB", "1.2 MB", "2.35 GB": a file's size
  static String size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
    return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
  }

  /// "0:07", "1:23": a voice message's length (seconds)
  static String duration(num seconds) {
    final s = seconds.round();
    return '${s ~/ 60}:${_two(s % 60)}';
  }

  /// "2,184": counts with a thousands separator
  static String count(int n) {
    final s = n.abs().toString();
    final out = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  /// "1.2k", "34k", "1.5M": short counts for badges
  static String compact(int n) {
    if (n < 1000) return '$n';
    if (n < 1000000) return n < 10000 ? '${_trim(n / 1000)}k' : '${(n / 1000).round()}k';
    return '${_trim(n / 1000000)}M';
  }

  /// the months in the app's language (ConfigService, `time.months`)
  static List<String> months = const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// The day a message belongs to, for the day separators: "Today", "Yesterday", or "12 Dec".
  /// [today] and [yesterday] are the translated words.
  static String day(DateTime t, DateTime now, {required String today, required String yesterday}) {
    final d = DateTime(t.year, t.month, t.day), n = DateTime(now.year, now.month, now.day);
    final diff = n.difference(d).inDays;
    if (diff == 0) return today;
    if (diff == 1) return yesterday;
    return '${t.day} ${months[t.month - 1]}${t.year != now.year ? ' ${t.year}' : ''}';
  }

  /// Initials for an avatar without photo: "Ana Ruiz" → "AR", "ana" → "AN"
  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first.runes.toList();
      return String.fromCharCodes(p.take(2)).toUpperCase();
    }
    return (String.fromCharCode(parts.first.runes.first) + String.fromCharCode(parts.last.runes.first)).toUpperCase();
  }

  /// the end of something coming: "08:00" within a day, else "21/12 14:00"
  static String until(DateTime t, DateTime now) => t.difference(now) < const Duration(hours: 24) ? time(t) : '${t.day}/${t.month} ${time(t)}';

  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _trim(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }
}
