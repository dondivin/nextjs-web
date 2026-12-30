import 'package:flutter/foundation.dart';

/// What a voice message says, written down by this phone and kept with it.
@immutable
class OcVoiceText {
  const OcVoiceText({required this.lang, required this.text, this.open = true});

  /// the language it was heard in ("fr-FR")
  final String lang;
  final String text;

  /// shown under the voice message (hidden again: kept, not shown)
  final bool open;
}

/// A language this phone can write down by itself.
@immutable
class OcVoiceLang {
  const OcVoiceLang({required this.tag, required this.name, this.ready = true});

  final String tag, name;

  /// false: the phone downloads it first, once
  final bool ready;

  String get code => tag.split('-').first.toLowerCase();

  static OcVoiceLang? parse(Object? j) => switch (j) {
        {'tag': final String tag, 'name': final String name} when tag.isNotEmpty && name.isNotEmpty =>
          OcVoiceLang(tag: tag, name: name[0].toUpperCase() + name.substring(1), ready: j['ready'] != false),
        _ => null,
      };
}

/// How the writing of one voice message goes, while there is no text.
enum OcVoiceTextState {
  /// the phone listens to it
  reading,

  /// the phone downloads the language
  getting,

  /// nothing was understood
  none,

  /// the language comes later: the phone downloads it in its own time
  later,

  /// iPhone: Siri and Dictation are off
  off,
  failed;

  bool get busy => this == reading || this == getting;
}
