import '../services/api/generated/api_models.g.dart';

/// A place in a message: where its author was at that moment (never live). In a sealed message it comes from another phone, so
/// everything is checked here ([parse]).
class OcPlace {
  const OcPlace({required this.lat, required this.lng, this.acc, this.name = ''});

  final double lat, lng;

  /// metres around it
  final int? acc;

  /// the street or the place, as its author sent it
  final String name;

  static const nameMax = 100;

  /// null: [m] has no place
  static OcPlace? of(ApiMessage m) => m.loc == null ? null : parse(m.loc!.toJson());

  static OcPlace? parse(Object? j) {
    if (j is! Map) return null;
    final lat = j['lat'], lng = j['lng'], acc = j['acc'], name = j['name'];
    if (lat is! num || lng is! num || !lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) return null;
    return OcPlace(
      lat: _round(lat),
      lng: _round(lng),
      acc: acc is num && acc.isFinite && acc >= 0 && acc <= 100000 ? acc.round() : null,
      name: name is String ? String.fromCharCodes(name.trim().replaceAll(RegExp(r'\s+'), ' ').runes.take(nameMax)) : '',
    );
  }

  OcPlace named(String name) => parse({...toJson(), 'name': name})!;

  /// about a metre
  static double _round(num v) => (v * 1e5).round() / 1e5;

  Map<String, Object?> toJson() => {'lat': lat, 'lng': lng, 'acc': ?acc, if (name.isNotEmpty) 'name': name};

  /// "-1.95012, 30.06124"
  String get coordinates => _at.replaceFirst(',', ', ');
  String get _at => '${_plain(lat)},${_plain(lng)}';
  static String _plain(double v) => v.toStringAsFixed(5).replaceFirst(RegExp(r'\.?0+$'), '');

  /// "12 m", "1.2 km" (the number and its unit stay on one line)
  static String metres(int m) => m < 1000 ? '$m\u00a0m' : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0).replaceFirst(RegExp(r'\.0$'), '')}\u00a0km';

  /// The message's text, for older apps: the name and a map link (as the server writes it: src/chat/cards.ts).
  String get text => '${name.isEmpty ? '' : '$name\n'}$_link$_at';
  static const _link = 'https://maps.google.com/?q=';

  /// a quote of such a message: its name alone, or [label] when it has none ([text] itself when it isn't one)
  static String quoted(String text, String label) {
    final i = text.indexOf(_link);
    if (i < 0 || text.substring(i).contains(RegExp(r'\s')) || (i > 0 && text[i - 1] != '\n')) return text;
    return i == 0 ? label : text.substring(0, i).trim();
  }

  /// Where the phone's maps show it, best first.
  List<Uri> maps({required bool iPhone}) => [
        if (iPhone)
          Uri.https('maps.apple.com', '/', {'ll': _at, 'q': name.isEmpty ? _at : name})
        else
          // (brackets would end the label too early)
          Uri.parse('geo:$_at?q=${Uri.encodeComponent(name.isEmpty ? _at : '$_at(${name.replaceAll(RegExp(r'[()]'), ' ')})')}'),
        Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': _at}),
      ];
}
