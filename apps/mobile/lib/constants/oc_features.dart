/// Parts of the app that are built but switched off until they are integrated. One switch each, so turning one on
/// brings its tab and screens back without touching anything else.
class OcFeatures {
  OcFeatures._();

  /// Football: the match tabs and cards in the chat list, the match rooms and the "catch up" card.
  static const matches = false;

  /// The Watch and Radio tabs of the bottom menu.
  static const streaming = false;

  /// The Calls tab of the bottom menu (the history, calling back).
  static const calls = true;

  /// App lock (Face ID, fingerprint, passcode).
  static const appLock = true;
}
