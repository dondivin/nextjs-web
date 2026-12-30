import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../models/voice_text.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'config_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee_service.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// Voice messages as text. **The phone writes it itself** (VoiceText.swift, VoiceText.kt: on-device recognition only): no
/// recording and no text goes to our server, to Apple or to Google, so an encrypted chat stays one. The text is kept in the
/// phone's encrypted database and goes with its message (deleted, disappeared, chat cleared, signed out).
class VoiceTextService with ListenableServiceMixin {
  static const channel = MethodChannel('talkbie/voice_text');

  final _log = locator<LoggerService>();
  VoiceTextRepository get _repo => VoiceTextRepository();
  StorageService get _storage => locator<StorageService>();

  /// what this phone can write down; empty: nothing is offered
  List<OcVoiceLang> langs = const [];
  bool get can => langs.isNotEmpty;
  String? _langsIn;
  Future<void>? _asking;

  final _texts = <String, OcVoiceText>{};
  final _states = <String, OcVoiceTextState>{};
  StreamSubscription<Set<String>>? _gone;
  bool _loaded = false;

  /// asked when a chat opens; cheap after the first time
  Future<void> ready() async {
    _gone ??= _repo.erased.listen((ids) {
      _texts.removeWhere((id, _) => ids.contains(id));
      _states.removeWhere((id, _) => ids.contains(id));
      notifyListeners();
    });
    if (!_loaded) {
      _loaded = true;
      _texts.addAll(await _repo.all());
      if (_texts.isNotEmpty) notifyListeners();
    }
    final locale = locator<ConfigService>().locale;
    if (_langsIn == locale) return;   // (their names are in the app's language)
    await (_asking ??= _ask(locale).whenComplete(() => _asking = null));
  }

  Future<void> _ask(String locale) async {
    try {
      final list = await channel.invokeMethod<List<Object?>>('languages', {'locale': locale}) ?? const [];
      final all = [for (final x in list) ?OcVoiceLang.parse(x)];
      // the app's own language first, then the ones already here, by name
      all.sort((a, b) {
        int rank(OcVoiceLang l) => l.code == locale ? 0 : l.ready ? 1 : 2;
        return rank(a) != rank(b) ? rank(a) - rank(b) : a.name.compareTo(b.name);
      });
      langs = all;
      _langsIn = locale;
      notifyListeners();
    } on MissingPluginException {
      _langsIn = locale;   // (not a phone)
    } catch (e) {
      _log.warn('voice text: the languages are not known', e);
    }
  }

  OcVoiceText? of(String id) => _texts[id];
  OcVoiceTextState? state(String id) => _states[id];

  /// the language of the last one written down; null until the first choice (one language only: no question)
  OcVoiceLang? get lang {
    if (langs.length == 1) return langs.single;
    final tag = _storage.read(OcStorageKeys.voiceTextLang);
    return langs.where((l) => l.tag == tag).firstOrNull;
  }

  Future<void> setLang(OcVoiceLang l) => _storage.write(OcStorageKeys.voiceTextLang, l.tag);

  /// iPhone: how the permission stands ("granted", "ask", "blocked"), after asking when [ask]
  Future<String> iPhonePermission({bool ask = false}) async {
    try {
      return await channel.invokeMethod<String>('permission', {'ask': ask}) ?? 'blocked';
    } catch (_) {
      return 'blocked';
    }
  }

  Future<void> show(String id, bool open) async {
    final had = _texts[id];
    if (had == null) return;
    await _keep(id, OcVoiceText(lang: had.lang, text: had.text, open: open));
  }

  /// a message that failed: its line goes away
  void forget(String id) {
    if (_states.remove(id) != null) notifyListeners();
  }

  Future<void> _last = Future.value();

  /// Write [m] down in [l], one message at a time. What comes of it: [of], or [state].
  Future<void> write(ApiMessage m, OcVoiceLang l) {
    if (m.voice == null || (_states[m.id]?.busy ?? false)) return Future.value();
    _set(m.id, OcVoiceTextState.reading);
    return _last = _last.then((_) => _write(m, l));
  }

  Future<void> _write(ApiMessage m, OcVoiceLang l) async {
    File? copy;
    try {
      copy = await _copy(m);
      if (copy == null) return _set(m.id, OcVoiceTextState.failed);
      if (!l.ready && !await _get(m.id, l)) return;
      final args = {'path': copy.path, 'lang': l.tag, 'seconds': m.voice!.dur.toDouble()};
      String? said;
      try {
        said = await channel.invokeMethod<String>('read', args);
      } on PlatformException catch (e) {
        // (the phone threw the language away since: once more)
        if (e.code != 'download' || !await _get(m.id, l)) rethrow;
        said = await channel.invokeMethod<String>('read', args);
      }
      final text = said?.trim() ?? '';
      if (text.isEmpty) return _set(m.id, OcVoiceTextState.none);
      _states.remove(m.id);
      await _keep(m.id, OcVoiceText(lang: l.tag, text: text));
    } on PlatformException catch (e) {
      if (_states[m.id] == OcVoiceTextState.later) return;
      _set(m.id, switch (e.code) { 'none' => OcVoiceTextState.none, 'off' => OcVoiceTextState.off, _ => OcVoiceTextState.failed });
    } catch (e) {
      _log.warn('voice text: not written', e);
      _set(m.id, OcVoiceTextState.failed);
    } finally {
      unawaited(copy?.delete().then<void>((_) {}).catchError((Object _) {}));
    }
  }

  /// the phone downloads the language [l]; false: not now (the message says why)
  Future<bool> _get(String id, OcVoiceLang l) async {
    _set(id, OcVoiceTextState.getting);
    try {
      final how = await channel.invokeMethod<String>('download', {'lang': l.tag});
      if (how == 'ready') {
        langs = [for (final x in langs) x.tag == l.tag ? OcVoiceLang(tag: x.tag, name: x.name) : x];
        _set(id, OcVoiceTextState.reading);
        return true;
      }
      _langsIn = null;   // (asked again next time: it may be here then)
      _set(id, OcVoiceTextState.later);
    } catch (e) {
      _log.warn('voice text: the language did not come', e);
      _set(id, OcVoiceTextState.failed);
    }
    return false;
  }

  /// its recording as a file with the right ending (the phones go by it), only while it is read
  Future<File?> _copy(ApiMessage m) async {
    var url = m.voice!.url;
    if (url.startsWith('sealed:')) url = await locator<E2eeService>().openSealed(url) ?? '';
    if (url.isEmpty) return null;
    final api = locator<ApiService>();
    final Uint8List? bytes = url.startsWith('file:') ? await locator<E2eeService>().fileBytes(url) : await api.download(api.fileUrl(url));
    if (bytes == null || bytes.length < 12) return null;
    final f = File('${(await tempDir()).path}/voice-text-${DateTime.now().microsecondsSinceEpoch}.${_ending(bytes)}');
    return f.writeAsBytes(bytes, flush: true);
  }

  /// (tests: a folder of theirs)
  static Future<Directory> Function() tempDir = getTemporaryDirectory;

  static String _ending(Uint8List b) {
    String at(int i, int n) => String.fromCharCodes(b.sublist(i, i + n));
    if (at(4, 4) == 'ftyp') return 'm4a';
    if (at(0, 4) == 'OggS') return 'ogg';
    if (at(0, 4) == 'RIFF') return 'wav';
    if (b[0] == 0x1A && b[1] == 0x45) return 'webm';
    return b[0] == 0xFF && b[1] & 0xF6 == 0xF0 ? 'aac' : 'mp3';
  }

  void _set(String id, OcVoiceTextState s) {
    _states[id] = s;
    notifyListeners();
  }

  /// kept first, then shown; a message gone meanwhile leaves nothing
  Future<void> _keep(String id, OcVoiceText t) async {
    if (await _repo.put(id, t)) {
      _texts[id] = t;
    } else {
      _texts.remove(id);
    }
    notifyListeners();
  }

  /// signed out: nothing of the account stays (the database is emptied by itself)
  void reset() {
    _texts.clear();
    _states.clear();
    _loaded = false;
    notifyListeners();
  }
}
