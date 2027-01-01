import 'dart:async';
import 'dart:convert';

import '../app/app.locator.dart';
import 'api/generated/api_client.g.dart' show OcUpload;
import 'api/generated/api_models.g.dart';
import 'db/oc_repositories.dart';
import 'logger_service.dart';
import 'api_service.dart';
import 'chat_service.dart';
import 'config_service.dart';

/// Everything about running a group or channel (E1–E9, API §8.5–8.6): info, joining with answers, creating and
/// changing rooms, members, invites, the invite link, archive / delete. After a change the group list is refreshed
/// (ChatService), so every screen follows.
class RoomService {
  ApiService get _api => locator<ApiService>();
  ChatService get _chat => locator<ChatService>();

  // ---- the last answers, kept on the phone: a screen shows them at once, then the fresh ones ----
  KeptAnswerRepository get _kept => KeptAnswerRepository();

  Future<Map<String, Object?>?> _keptJson(String key) async {
    try {
      final raw = await _kept.read(key);
      return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
    } catch (e) {
      locator<LoggerService>().warn('rooms: kept $key unreadable', e);
      return null;
    }
  }

  void _keep(String key, Object? json) => unawaited(_kept.write(key, json == null ? null : jsonEncode(json)).catchError((Object e) {
        locator<LoggerService>().warn('rooms: $key not kept', e);
      }));

  /// people from a kept answer: only those not known yet (what came since is newer)
  void _keptPeople(Map<String, ApiProfile> p) => p.forEach((k, v) => _chat.profiles.putIfAbsent(k, () => v));

  /// E1, from the phone (null: never opened here)
  Future<ApiRoomInfoResult?> keptInfo(String id) async {
    final j = await _keptJson('info:$id');
    if (j == null) return null;
    final r = ApiRoomInfoResult.fromJson(j);
    _keptPeople(r.profiles);
    return r;
  }

  /// E5, from the phone (null: never opened here)
  Future<ApiRoomMembersResult?> keptMembers(String id) async {
    final j = await _keptJson('members:$id');
    if (j == null) return null;
    final r = ApiRoomMembersResult.fromJson(j);
    _keptPeople(r.profiles);
    return r;
  }

  /// E7, from the phone: (known, the token or null when there is no link)
  Future<(bool, String?)> keptInviteToken(String id) async {
    final j = await _keptJson('invite:$id');
    return j == null ? (false, null) : (true, j['token'] as String?);
  }

  /// E1: about a room, its members and their roles (anyone who can see it)
  Future<ApiRoomInfoResult> info(String id) async {
    final r = await _api.api.roomInfo(ApiRoomInfoInput(id: id));
    _chat.profiles.addAll(r.profiles);
    _keep('info:$id', r.toJson());
    return r;
  }

  /// E2: join (or ask to join) with my answers; the new status
  Future<ApiGroupJoinResultStatus?> join(String id, {Map<String, String>? answers}) async {
    final r = await _api.api.groupJoin(ApiGroupJoinInput(id: id, answers: answers == null || answers.isEmpty ? null : answers));
    await _chat.refreshGroups();
    return r.status;
  }

  /// E2: change my answers
  Future<void> answer(String id, Map<String, String> answers) async {
    await _api.api.groupAnswers(ApiGroupAnswersInput(id: id, answers: answers));
    await _chat.refreshGroups();
  }

  /// E3: a new room; its id
  Future<String> create(ApiRoomCreateInput input) async {
    final r = await _api.api.roomCreate(input);
    await _chat.refreshGroups();
    return r.id;
  }

  /// E4: save every field (the server replaces them all)
  Future<void> update(ApiRoomUpdateInput input) async {
    await _api.api.roomUpdate(input);
    await _chat.refreshGroups();
  }

  /// E4: the room's colours
  Future<void> color(String id, String gradient) async {
    await _api.api.roomColor(ApiRoomColorInput(id: id, gradient: gradient));
    await _chat.refreshGroups();
  }

  /// E1, E3, E4: the room's picture (already cropped); null takes it away
  Future<void> photo(String id, OcUpload? file) async {
    await _api.api.roomPhoto(id: id, file: file, remove: file == null ? '1' : null);
    await _chat.refreshGroups();
  }

  /// E5: members, requests and invites with their answers (admins)
  Future<ApiRoomMembersResult> members(String id) async {
    final r = await _api.api.roomMembers(ApiRoomMembersInput(id: id));
    _chat.profiles.addAll(r.profiles);
    _keep('members:$id', r.toJson());
    return r;
  }

  /// E5 / E6: invite · accept · decline · remove · admin · unadmin
  Future<void> member(String id, String uid, ApiRoomMemberInputAction action) async {
    await _api.api.roomMember(ApiRoomMemberInput(id: id, uid: uid, action: action));
    await _chat.refreshGroups();
  }

  /// E3: invite everyone chosen for a new group, a few at a time; who could not be invited
  Future<List<String>> inviteAll(String id, List<String> uids) async {
    final left = <String>{};
    for (var i = 0; i < uids.length; i += 4) {
      await Future.wait([
        for (final uid in uids.skip(i).take(4))
          _api.api.roomMember(ApiRoomMemberInput(id: id, uid: uid, action: ApiRoomMemberInputAction.invite)).then<void>((_) {}, onError: (Object e) {
            locator<LoggerService>().warn('rooms: someone not invited', e);
            left.add(uid);
          }),
      ]);
    }
    await _chat.refreshGroups();
    return [for (final uid in uids) if (left.contains(uid)) uid];
  }

  /// E6: members to invite, by username
  Future<List<ApiPerson>> findPeople(String id, String q) async {
    final r = await _api.api.people(ApiPeopleInput(q: q, room: id));
    if (r.profiles != null) _chat.profiles.addAll(r.profiles!);
    return r.people;
  }

  /// E7: the invite link's token (peek: don't make one) — null when there is none
  Future<String?> inviteToken(String id, ApiRoomInviteInputAction action) async {
    final token = (await _api.api.roomInvite(ApiRoomInviteInput(id: id, action: action))).token;
    _keep('invite:$id', {'token': token});
    return token;
  }

  /// the full link people open (needs the website's address from the configuration)
  String? inviteUrl(String token) {
    final c = locator<ConfigService>().config;
    final site = c?.siteUrl;
    if (site == null || site.isEmpty) return null;
    return '$site/${c!.locale}/chat/join-$token';
  }

  /// E8: what a link leads to, before joining (null: the link doesn't work)
  Future<ApiJoinLookResultRoom?> lookLink(String token) async => (await _api.api.joinLook(ApiJoinLookInput(token: token))).room;

  /// E8: join with a link; the room
  Future<ApiJoinLinkResult> joinLink(String token) async {
    final r = await _api.api.joinLink(ApiJoinLinkInput(token: token));
    await _chat.refreshGroups();
    return r;
  }

  /// E9: archive (hidden, kept) or delete for good
  Future<void> remove(String id, ApiRoomRemoveInputMode mode) async {
    await _api.api.roomRemove(ApiRoomRemoveInput(id: id, mode: mode));
    await _chat.refreshGroups();
  }
}
