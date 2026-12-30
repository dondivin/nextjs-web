import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../models/chat_room.dart';
import '../models/oc_error.dart';
import '../models/translation.dart';
import '../utils/local_lang.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'db/oc_repositories.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// Messages in another language (J9). Who does it depends on the chat (owner, 30 Dec 2026):
///  - **private chats, the help chat and encrypted groups: this phone alone** (Translate.swift: Apple's translation, iOS 18;
///    Translate.kt: ML Kit on the phone). The message goes nowhere, so an encrypted chat stays one.
///  - open rooms (lounge, match rooms, channels, groups without encryption), which the server reads anyway: the server asks
///    Google, that also knows Kirundi and Kinyarwanda. When it can't, the phone tries.
/// The translation is kept in the phone's encrypted database and goes with its message.
class TranslateService with ListenableServiceMixin {
  static const channel = MethodChannel('talkbie/translate');

  final _log = locator<LoggerService>();
  TranslationRepository get _repo => TranslationRepository();
  StorageService get _storage => locator<StorageService>();
  ConfigService get _config => locator<ConfigService>();

  /// what this phone can translate; empty: nothing
  List<OcTrLang> phone = const [];
  String? _phoneIn;
  Future<void>? _asking;

  final _done = <String, OcTranslation>{};
  final _states = <String, OcTrStatus>{};
  StreamSubscription<Set<String>>? _gone;
  bool _loaded = false;

  /// asked when a chat opens; cheap after the first time
  Future<void> ready() async {
    _gone ??= _repo.erased.listen((ids) {
      _done.removeWhere((id, _) => ids.contains(id));
      _states.removeWhere((id, _) => ids.contains(id));
      notifyListeners();
    });
    if (!_loaded) {
      _loaded = true;
      _done.addAll(await _repo.all());
      if (_done.isNotEmpty) notifyListeners();
    }
    final locale = _config.locale;
    if (_phoneIn == locale) return;   // (their names are in the app's language)
    await (_asking ??= _ask(locale).whenComplete(() => _asking = null));
  }

  Future<void> _ask(String locale) async {
    try {
      final list = await channel.invokeMethod<List<Object?>>('languages', {'locale': locale}) ?? const [];
      phone = [for (final x in list) ?OcTrLang.parse(x)]..sort((a, b) => a.name.compareTo(b.name));
      _phoneIn = locale;
      notifyListeners();
    } on MissingPluginException {
      _phoneIn = locale;   // (not a phone)
    } catch (e) {
      _log.warn('translate: the languages are not known', e);
    }
  }

  /// the server may read this chat's messages anyway: it asks Google for them
  bool isOpen(String room) {
    if (OcRoomIds.oneToOne(room)) return false;
    if (OcRoomIds.groupId(room) == null) return true;   // the lounge, a match
    final g = locator<ChatService>().groupOf(room);
    return g != null && g.e2ee != true;
  }

  List<OcTrLang> get _google => [for (final l in _config.config?.translate?.langs ?? const <ApiConfigTranslateLangsItem>[]) OcTrLang(code: l.code, name: l.name)];

  /// Google is the one asked for [room] (an open room, and the server has its key); else this phone
  bool asksGoogle(String room) => isOpen(room) && _google.isNotEmpty;

  /// into what the messages of [room] can be translated: the app's language first; empty: not at all
  List<OcTrLang> langs(String room) {
    final google = isOpen(room) ? _google : const <OcTrLang>[], all = google.isNotEmpty ? google : phone;
    final mine = all.where((l) => _same(l.code, _config.locale));
    return [...mine, ...all.where((l) => !mine.contains(l))];
  }

  static bool _same(String a, String b) => a.split('-').first.toLowerCase() == b.split('-').first.toLowerCase();

  /// the one picked last, else the app's own
  OcTrLang? into(String room) {
    final all = langs(room), picked = _storage.read(OcStorageKeys.translateTo);
    return all.where((l) => l.code == picked).firstOrNull ?? all.where((l) => picked != null && _same(l.code, picked)).firstOrNull ?? all.where((l) => _same(l.code, _config.locale)).firstOrNull;
  }

  Future<void> setInto(OcTrLang l) => _storage.write(OcStorageKeys.translateTo, l.code);

  /// the translation of [m] as it is now
  OcTranslation? of(ApiMessage m) {
    final had = _done[m.id];
    if (had == null || had.source == m.text) return had;
    _done.remove(m.id);   // (edited since: what it said before doesn't stay either)
    unawaited(_repo.remove(m.id));
    return null;
  }

  OcTrStatus? status(String id) => _states[id];

  Future<void> show(ApiMessage m, bool open) async {
    final had = of(m);
    if (had != null) await _keep(m, had.shown(open));
  }

  /// the line about a message that wasn't translated goes away
  void forget(String id) {
    if (_states.remove(id) != null) notifyListeners();
  }

  /// a chat is left: why something wasn't translated isn't said again next time
  void tidy() => _states.removeWhere((_, s) => !s.state.waits);

  /// Translate [m] of [room] into [to]. What comes of it: [of], or [status]. [download]: asked before the phone downloads a
  /// language ([lang], about [mb] MB); no: nothing happens.
  Future<void> translate(ApiMessage m, String room, OcTrLang to, {required Future<bool> Function(String lang, int mb) download}) async {
    final text = m.text;
    if (text.trim().isEmpty || (_states[m.id]?.state.waits ?? false)) return;
    _set(m.id, OcTrState.busy);
    String? said;
    try {
      if (isOpen(room) && _google.any((l) => l.code == to.code)) {
        try {
          final r = await locator<ApiService>().api.translate(ApiTranslateInput(id: m.id, to: to.code, locale: _config.locale));
          if (r.from.isNotEmpty && _same(r.from, to.code)) return _set(m.id, OcTrState.same, lang: r.name.isEmpty ? to.name : r.name);
          return await _keep(m, OcTranslation(source: text, text: r.text, to: to.code, from: r.name, google: true));
        } on OcError catch (e) {
          said = e.message;
          if (!phone.any((l) => _same(l.code, to.code))) return _set(m.id, OcTrState.failed, message: said);
          // (no more for this month, or no answer: the phone tries)
        }
      }
      await _byPhone(m, text, to, download);
    } on PlatformException catch (e) {
      final lang = e.details is String && (e.details as String).isNotEmpty ? e.details as String : null;
      switch (e.code) {
        case 'cancelled':
          forget(m.id);
        case 'same':
          _set(m.id, OcTrState.same, lang: lang ?? to.name);
        case 'cant' when lang != null:
          _set(m.id, OcTrState.cant, lang: lang, message: said);
        case 'unknown' || 'cant':
          _set(m.id, OcTrState.unknown, message: said);
        default:
          _set(m.id, OcTrState.failed, message: said);
      }
    } catch (e) {
      _log.warn('translate: not done', e.runtimeType);
      _set(m.id, OcTrState.failed, message: said);
    }
  }

  Future<void> _byPhone(ApiMessage m, String text, OcTrLang to, Future<bool> Function(String, int) download) async {
    final guess = OcLocalLang.of(text);
    if (guess != null) {
      if (_same(guess, to.code)) throw PlatformException(code: 'same', details: OcLocalLang.name(guess));
      if (!phone.any((l) => l.code == guess)) throw PlatformException(code: 'cant', details: OcLocalLang.name(guess));
    }
    // (Google's code and the phone's differ for some: zh-CN, zh)
    final into = (phone.where((l) => l.code == to.code).firstOrNull ?? phone.where((l) => _same(l.code, to.code)).firstOrNull)?.code;
    if (into == null) throw PlatformException(code: 'cant', details: to.name);
    final args = {'text': text, 'to': into, 'from': ?guess, 'locale': _config.locale};
    Map<Object?, Object?>? r;
    try {
      r = await channel.invokeMapMethod('translate', args);
    } on PlatformException catch (e) {
      if (e.code != 'download') rethrow;
      final d = e.details as Map;
      if (!await download(d['name'] as String, (d['mb'] as num).toInt())) return forget(m.id);
      _set(m.id, OcTrState.getting);
      await channel.invokeMethod<void>('download', {'from': d['from'], 'to': into});
      _phoneIn = null;   // (what is ready changed)
      _set(m.id, OcTrState.busy);
      r = await channel.invokeMapMethod('translate', {...args, 'from': d['from']});
    }
    final said = (r?['text'] as String?)?.trim() ?? '';
    if (said.isEmpty) throw PlatformException(code: 'failed');
    await _keep(m, OcTranslation(source: text, text: said, to: to.code, from: r!['name'] as String? ?? '', google: byGoogle));
  }

  /// the phone's own translation is Google's on Android (ML Kit), Apple's on an iPhone
  static bool byGoogle = Platform.isAndroid;

  void _set(String id, OcTrState s, {String? lang, String? message}) {
    _states[id] = (state: s, lang: lang, message: message);
    notifyListeners();
  }

  /// kept first, then shown; a message gone meanwhile leaves nothing
  Future<void> _keep(ApiMessage m, OcTranslation t) async {
    final here = await _repo.put(m.id, t);
    if (here) {
      _done[m.id] = t;
    } else {
      _done.remove(m.id);
    }
    _states.remove(m.id);
    notifyListeners();
  }

  /// signed out: nothing of the account stays (the database is emptied by itself)
  void reset() {
    _done.clear();
    _states.clear();
    _loaded = false;
    notifyListeners();
  }
}
