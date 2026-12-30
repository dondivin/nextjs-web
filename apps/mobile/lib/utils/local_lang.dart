/// Kirundi, Kinyarwanda and Swahili, told by their everyday words. The phones' own recognisers don't know the first two (an
/// iPhone takes "Ninde agiye ku kabari…" for Indonesian and would "translate" it), and an iPhone doesn't know the third.
abstract final class OcLocalLang {
  static const rundi = 'rn', rwanda = 'rw', swahili = 'sw';

  /// Kirundi or Kinyarwanda, which of the two can't be told
  static const either = 'rn/rw';

  static const _names = {rundi: 'Kirundi', rwanda: 'Kinyarwanda', either: 'Kirundi / Kinyarwanda', swahili: 'Swahili'};
  static String? name(String code) => _names[code];

  static final _rn = _set('amahoro amakuru murakoze urakoze murakaza mwaramutse mwiriwe bwakeye bite ego oya yego ndi uri ari turi muri bari ndagukunda '
      'ndashaka ndabona ndaje nzoza tuzoza azoza uzoza tuzobonana ntuza ntabwo nta sinzi ninde nde iki ki gute ryari hehe he kubera kuko kandi canke cane '
      'ariko rero none ubu ejo uyu uno munsi umunsi ijoro bagenzi mugenzi umugenzi abantu umuntu abana umwana inshuti umugabo umugore '
      'amafranga amafaranga umupira umukino ikipe gutsinda batsinze turatsinze intsinzi iwacu iwanyu hano hariya aho wewe jewe jye twebwe mwebwe '
      'bose vyose vyiza neza sawa nibaza ngaha ngo ku mu na ni wa ya ba mwa kwa kuri');
  static final _sw = _set('habari asante sana karibu ndiyo ndio hapana kwa ya wa ni na la za cha kwamba leo kesho jana sasa mimi wewe yeye sisi nyinyi wao '
      'nini nani wapi lini kwanini kama lakini kuna hakuna tutaonana rafiki rafiki mpira timu saa usiku asubuhi pia bado au nzuri vizuri sawa hii hiyo '
      'huyu hapa hapo pale nataka nitafika nitakuja tunaenda anaenda naenda unaenda mchezo mechi goli tumeshinda watu mtu mtoto watoto pole '
      'jambo mambo poa kabisa tafadhali samahani ninakupenda nakupenda siku wiki mwezi mwaka kila zaidi');

  /// words that only one of the two has, or its spelling
  static final _onlyRn = _set('cane canke ego vyose vyiza ico ivyo ntaco jewe nzoza tuzoza azoza uzoza tuzobonana amafranga none umugenzi bagenzi bwakeye');
  static final _onlyRw = _set('cyane cyangwa yego ntabwo byose byiza icyo ibyo ntacyo jye amafaranga');

  /// how their longer words begin
  static final _starts = RegExp(r'^(umu|aba|imi|iki|ibi|igi|ama|uru|ubu|uku|aka|utu|ndi|nda|ntu|nta|tura|tuzo|mura|bara|buri|uwu|aya|iyi|ivy|iby)[a-z]{2,}$');

  static Set<String> _set(String s) => s.split(' ').toSet();

  /// one of the codes above; null: none of them
  static String? of(String text) {
    final words = [for (final m in RegExp(r"[a-zà-öø-ÿ']+").allMatches(text.toLowerCase())) m[0]!.replaceAll("'", '')].where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return null;
    // (two letters say little: many languages have them)
    double score(Set<String> known, {RegExp? starts}) {
      var s = 0.0;
      for (final w in words) {
        s += known.contains(w) ? (w.length > 6 ? 1.5 : w.length > 3 ? 1 : .5) : (starts?.hasMatch(w) ?? false) ? .6 : 0;
      }
      return s;
    }

    final rn = score(_rn, starts: _starts), sw = score(_sw), best = rn > sw ? rn : sw;
    if (best < (words.length <= 2 ? 1 : 1.5) || best / words.length < .3 || rn == sw) return null;
    if (sw > rn) return swahili;
    final a = words.where((w) => _onlyRn.contains(w) || w.startsWith('vy') || w.contains('zo') && w.startsWith('tu')).length;
    final b = words.where((w) => _onlyRw.contains(w) || w.contains('cy') || w.startsWith('by')).length;
    return a > b ? rundi : b > a ? rwanda : either;
  }
}
