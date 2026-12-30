/// A page that can say something in a line of its own (`OcPageNotes`, or a chat with its line over the message box).
class OcNotePlace {
  const OcNotePlace({required this.onScreen, required this.say, this.clear, this.id});

  /// nothing covers it (a sheet, a dialog, another page)
  final bool Function() onScreen;
  final void Function(String text, {required bool problem, required bool stays}) say;
  final void Function()? clear;

  /// for a page others have to know about ([PageNoteService.at]): the call screens, which close by themselves
  final String? id;
}

/// What a person has to know, as a line of the page they are on. **There are no toasts in this app** (owner's rule, 30 Dec
/// 2026): nothing floats over a screen.
/// - it worked: say nothing, the screen shows it; nothing to see (a copied link): the button itself turns into a tick;
/// - it did not work, or something they did not do happened (signed out from the main phone): [say].
class PageNoteService {
  /// how long a line waits for a page that can show it (a dialog is open, the next page is on its way)
  static const waits = Duration(seconds: 30);

  /// the last thing said (tests read it)
  String? last;

  final _places = <OcNotePlace>[];
  ({String text, bool problem, bool stays, OcNotePlace? not, DateTime until})? _waiting;

  void enter(OcNotePlace p) => _places.add(p);
  void leave(OcNotePlace p) => _places.remove(p);

  OcNotePlace? get _now {
    for (final p in _places.reversed) {
      if (p.onScreen()) return p;
    }
    return null;
  }

  /// the page called [id] is the one on screen
  bool at(String id) => _now?.id == id;

  /// Say [text] on the page on screen; when something covers it, as soon as it is back.
  /// [problem] false: only to know. [stays]: until it is closed or the next try (forms), else it goes by itself.
  /// [leaving]: the page on screen is about to close, so the one after it says it.
  void say(String text, {bool problem = true, bool stays = false, bool leaving = false}) {
    last = text;
    final now = leaving ? null : _now;
    if (now != null) {
      _waiting = null;
      return now.say(text, problem: problem, stays: stays);
    }
    _waiting = (text: text, problem: problem, stays: stays, not: leaving ? _places.lastOrNull : null, until: DateTime.now().add(waits));
  }

  /// a new try: what the page on screen said about the one before goes
  void clear() => _now?.clear?.call();

  /// [p] is on screen (again): it says what was waiting
  void arrived(OcNotePlace p) {
    final w = _waiting;
    if (w == null || identical(w.not, p)) return;
    _waiting = null;
    if (DateTime.now().isBefore(w.until)) p.say(w.text, problem: w.problem, stays: w.stays);
  }
}
