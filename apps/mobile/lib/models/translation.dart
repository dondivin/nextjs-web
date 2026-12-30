import 'package:flutter/foundation.dart';

/// A message in another language, kept with it.
@immutable
class OcTranslation {
  const OcTranslation({required this.source, required this.text, required this.to, required this.from, required this.google, this.open = true});

  /// what the message said then: edited since, this is no longer its translation
  final String source;
  final String text;

  /// the code of the language it is in now
  final String to;

  /// the name of the language it was in; '' when not known
  final String from;

  /// by Google Translate (its name is shown with it), else by an iPhone itself
  final bool google;

  /// shown in place of the message (hidden again: kept)
  final bool open;

  OcTranslation shown(bool open) => OcTranslation(source: source, text: text, to: to, from: from, google: google, open: open);
}

/// A language to translate into, or from.
@immutable
class OcTrLang {
  const OcTrLang({required this.code, required this.name, this.ready = true});

  final String code, name;

  /// false: the phone downloads it first, once
  final bool ready;

  static OcTrLang? parse(Object? j) => switch (j) {
        {'code': final String code, 'name': final String name} when code.isNotEmpty && name.isNotEmpty =>
          OcTrLang(code: code, name: name[0].toUpperCase() + name.substring(1), ready: j['ready'] != false),
        _ => null,
      };
}

/// How a translation goes, while there is none.
enum OcTrState {
  busy,

  /// the phone downloads a language
  getting,

  /// it already is in that language
  same,

  /// its language wasn't recognised
  unknown,

  /// its language isn't one the phone can do
  cant,
  failed;

  bool get waits => this == busy || this == getting;
}

/// [lang]: the name of the language it is about; [message]: what the server said
typedef OcTrStatus = ({OcTrState state, String? lang, String? message});
