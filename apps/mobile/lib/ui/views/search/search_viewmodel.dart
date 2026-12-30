import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../constants/oc_storage_keys.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/session_service.dart';
import '../../../services/storage_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

enum OcSearchFilter { everything, people, groups, matches }

/// B2 Search (B2h before typing, B2n nothing found): chats whose name matches, then people (`people`, ≥ 2 letters;
/// people I already chat with are under Chats). Recent searches are kept on the phone.
class SearchViewModel extends ReactiveViewModel with OcTexts {
  /// [people]: opened on People (New chat → Find people), with what was typed there ([text])
  SearchViewModel({bool people = false, String text = ''}) {
    if (people && canFindPeople) filter = OcSearchFilter.people;
    if (text.trim().isNotEmpty) {
      query.text = text.trim();
      changed(query.text);
    }
  }

  final chat = locator<ChatService>();
  final _session = locator<SessionService>();
  final _storage = locator<StorageService>();
  final query = TextEditingController();
  Timer? _debounce;
  int _seq = 0;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  static const minPeople = 2;
  static const keepRecent = 8;

  OcSearchFilter filter = OcSearchFilter.everything;
  void setFilter(OcSearchFilter f) {
    filter = f;
    rebuildUi();
  }

  String get q => query.text.trim();
  bool get typing => q.isNotEmpty;

  /// people search is for members whose role has private chats
  bool get canFindPeople => _session.signedIn && (chat.perms?.privateChats ?? false);

  // ---- chats ----
  List<OcRoom> get chats {
    if (!typing || filter == OcSearchFilter.people && !_hasPeopleRooms) return const [];
    final needle = q.toLowerCase();
    return chat.rooms.where((r) {
      if (!r.title.toLowerCase().contains(needle)) return false;
      return switch (filter) {
        OcSearchFilter.everything => true,
        OcSearchFilter.people => r.isPerson,
        OcSearchFilter.groups => r.kind == OcRoomKind.group || r.kind == OcRoomKind.lounge,
        OcSearchFilter.matches => r.isMatch,
      };
    }).toList();
  }

  bool get _hasPeopleRooms => chat.rooms.any((r) => r.isPerson);

  // ---- people ----
  List<ApiPerson> _people = const [];
  bool searchingPeople = false;

  bool get showPeople => typing && canFindPeople && (filter == OcSearchFilter.everything || filter == OcSearchFilter.people);

  /// people found, without those already in my chats
  /// "@ana_bello", under the name of a person found
  String? handleOf(ApiPerson x) => (x.username ?? '').isEmpty ? null : '@${x.username}';

  List<ApiPerson> get people {
    final inChats = {for (final r in chat.rooms) if (r.isPerson) r.uid};
    return _people.where((x) => x.uid != chat.uid && !inChats.contains(x.uid)).toList();
  }

  /// the letters searched for people ("@ana" counts as "ana": the server looks up @usernames then)
  int get _peopleLength => q.replaceFirst(RegExp(r'^@+'), '').trim().length;

  bool get tooShort => showPeople && _peopleLength < minPeople;

  /// new people are found by their @username only (letters, digits, _): a name with spaces or accents finds only my
  /// chats and contacts, and People says how to find someone new
  static final _handle = RegExp(r'^@*[a-zA-Z0-9_]+$');
  bool get byName => showPeople && !tooShort && !_handle.hasMatch(q);
  bool get nothing => typing && !searchingPeople && chats.isEmpty && messageHits.isEmpty && (!showPeople || _peopleLength < minPeople || people.isEmpty);

  // ---- messages: the phone's own search (its database), like WhatsApp: no server, no wait ----
  List<({String room, ApiMessage m})> _hits = const [];
  int _hitSeq = 0;

  /// messages holding the words (Everything only), newest first
  List<({String room, ApiMessage m})> get messageHits => typing && q.length >= 2 && filter == OcSearchFilter.everything ? _hits : const [];

  Future<void> _findMessages() async {
    final mine = ++_hitSeq, needle = q;
    final found = needle.length < 2 ? const <({String room, ApiMessage m})>[] : await chat.searchMessages(needle, limit: 50);
    if (mine != _hitSeq) return;   // a newer search is on its way
    _hits = found;
    rebuildUi();
  }

  /// the chat a message was found in, and its name
  OcRoom? roomOf(String id) => chat.rooms.where((r) => r.id == id).firstOrNull;
  String hitTitle(({String room, ApiMessage m}) h) => roomOf(h.room)?.title ?? '';

  /// "Ben: see you at 8" in a group, the text alone in a one-to-one chat
  String hitPreview(({String room, ApiMessage m}) h) {
    final r = roomOf(h.room);
    final who = h.m.by == chat.uid ? t('chat.you') : chat.nameOf(h.m.by);
    return r == null || r.isPerson ? h.m.text : '$who: ${h.m.text}';
  }

  String hitTime(({String room, ApiMessage m}) h) => chat.listTime(chat.timeOf(h.m));

  Future<void> openMessage(({String room, ApiMessage m}) h) async {
    await _remember();
    await locator<NavigationService>().replaceWithConversationView(roomId: h.room, searchFor: q, atMessage: h.m.id);
  }

  void changed(String _) {
    _debounce?.cancel();
    unawaited(_findMessages());
    if (!showPeople || _peopleLength < minPeople || byName) {
      _people = const [];
      searchingPeople = false;
      rebuildUi();
      return;
    }
    searchingPeople = true;
    rebuildUi();
    _debounce = Timer(const Duration(milliseconds: 300), _findPeople);
  }

  Future<void> _findPeople() async {
    final mine = ++_seq, needle = q;
    try {
      final r = await locator<ApiService>().api.people(ApiPeopleInput(q: needle));
      if (mine != _seq) return;   // a newer search is on its way
      if (r.profiles != null) chat.profiles.addAll(r.profiles!);
      _people = r.people;
    } on OcError catch (e) {
      if (mine != _seq) return;
      _people = const [];
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    }
    searchingPeople = false;
    rebuildUi();
  }

  /// "Request sent", "Wants to chat with you", "Blocked"
  String? relation(String uid) => switch (chat.rels[uid]?.status) {
        ApiPmRelStatus.pendingOut => t('groups.requestedShort'),
        ApiPmRelStatus.pendingIn => t('people.wantsToChat'),
        ApiPmRelStatus.blocked => t('pm.blockedGate'),
        _ => null,
      };

  // ---- before typing ----
  List<String> get recent {
    try {
      final raw = _storage.read(OcStorageKeys.searches);
      return raw == null ? const [] : (jsonDecode(raw) as List<Object?>).whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _remember() async {
    if (q.length < 2) return;
    final list = [q, ...recent.where((x) => x.toLowerCase() != q.toLowerCase())].take(keepRecent).toList();
    await _storage.write(OcStorageKeys.searches, jsonEncode(list));
  }

  Future<void> clearRecent() async {
    await _storage.write(OcStorageKeys.searches, null);
    rebuildUi();
  }

  void useRecent(String s) {
    query.text = s;
    query.selection = TextSelection.collapsed(offset: s.length);
    changed(s);
  }

  /// online people, to start a chat with (B2h)
  List<String> get suggested => chat.onlineIds.take(12).toList();

  String? photoOf(String? url) => url == null || url.isEmpty ? null : locator<ApiService>().fileUrl(url);

  void clear() {
    query.clear();
    changed('');
  }

  // ---- results ----
  Future<void> openRoom(OcRoom r) async {
    await _remember();
    await locator<NavigationService>().replaceWithConversationView(roomId: r.id);
  }

  Future<void> openPerson(String uid) async {
    await _remember();
    await locator<NavigationService>().navigateToPersonView(uid: uid);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    query.dispose();
    super.dispose();
  }
}
