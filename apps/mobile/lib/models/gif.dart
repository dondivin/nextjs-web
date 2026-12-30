import '../services/api/generated/api_models.g.dart';

/// A GIF of KLIPY: its address there, its shape, and what it shows. In a sealed message it comes from another phone, so
/// everything is checked here ([parse]): only KLIPY's own addresses are ever loaded.
class OcGif {
  const OcGif({required this.url, required this.w, required this.h, this.title = '', this.small, this.tiny, this.preview});

  /// the animated picture a message shows
  final String url;
  final int w, h;

  /// in a word or two, for screen readers
  final String title;

  /// lighter copies for the grid, and a tiny still picture (`data:`) until they are there; only while picking
  final String? small, tiny, preview;

  /// a message's text, for older apps (as the server writes it: src/chat/cards.ts)
  static const text = 'GIF';

  double get ratio => w / h;

  /// null: [m] has no GIF
  static OcGif? of(ApiMessage m) => m.gif == null ? null : parse(m.gif!.toJson());

  static OcGif? parse(Object? j) {
    if (j is! Map) return null;
    final url = j['url'], w = j['w'], h = j['h'], title = j['title'];
    if (!_ours(url) || w is! num || h is! num || !w.isFinite || !h.isFinite || w < 1 || h < 1 || w > 4000 || h > 4000) return null;
    return OcGif(url: url as String, w: w.round(), h: h.round(), title: title is String ? _short(title) : '');
  }

  static final _host = RegExp(r'^static\d{0,2}\.klipy\.com$');

  /// the same rule as the server's (src/chat/gifs.ts)
  static bool _ours(Object? url) {
    if (url is! String || url.length > 600) return false;
    final u = Uri.tryParse(url);
    return u != null && u.scheme == 'https' && u.userInfo.isEmpty && u.port == 443 && _host.hasMatch(u.host);
  }

  static String _short(String s) => String.fromCharCodes(s.replaceAll(RegExp(r'\s+'), ' ').trim().runes.take(120));

  /// One result of KLIPY's API; null: nothing to show of it (an advertisement, no file).
  /// The files come as `hd` · `md` · `sm` (220 px) · `xs` (90 px). `hd` and `md` can be the same size on the screen with very
  /// different weights: the lighter one is sent, and the small one when both are heavy.
  static OcGif? klipy(Object? j) {
    if (j is! Map || j['type'] == 'ad' || j['file'] is! Map) return null;
    ({String url, int w, int h, int size})? at(String size) {
      final s = (j['file'] as Map)[size], f = s is Map ? s['webp'] ?? s['gif'] : null;
      if (f is! Map || !_ours(f['url']) || f['width'] is! num || f['height'] is! num) return null;
      final w = (f['width'] as num).round(), h = (f['height'] as num).round();
      return w < 1 || h < 1 ? null : (url: f['url'] as String, w: w, h: h, size: (f['size'] as num?)?.round() ?? 0);
    }

    final sm = at('sm'), xs = at('xs');
    final big = [?at('hd'), ?at('md')]..sort((a, b) => a.size.compareTo(b.size));
    final best = big.isNotEmpty && (big.first.size <= heavy || sm == null) ? big.first : sm ?? xs;
    if (best == null) return null;
    final blur = j['blur_preview'];
    return OcGif(
      url: best.url,
      w: best.w,
      h: best.h,
      title: j['title'] is String ? _short(j['title'] as String) : '',
      small: sm?.url,
      tiny: xs?.url,
      preview: blur is String && blur.startsWith('data:image/') ? blur : null,
    );
  }

  /// bytes: more than this isn't sent when there is a small one
  static const heavy = 700 * 1024;

  Map<String, Object?> toJson() => {'url': url, 'w': w, 'h': h, if (title.isNotEmpty) 'title': title};
}
