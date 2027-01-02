import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../constants/oc_features.dart';
import '../../../models/chat_room.dart';
import '../../../models/gif.dart';
import '../../../models/oc_error.dart';
import '../../../services/translate_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/page_note_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_open_chat.dart';
import '../../common/oc_room_media.dart';
import '../../common/oc_form_model.dart';

/// D1 Person card: someone's name, picture and presence, and what I can do with them (by relation).
class PersonViewModel extends ReactiveViewModel with OcTexts, OcRoomMedia {
  PersonViewModel({required this.uid, this.room});

  final String uid;
  final String? room;
  @override
  final chat = locator<ChatService>();
  final _e2ee = locator<E2eeService>();
  final _nav = locator<NavigationService>();
  final _translate = locator<TranslateService>()..ready().ignore();
  final _notes = locator<PageNoteService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _translate];

  bool get showSecurityCode => relation == OcRelation.chatting && _e2ee.sealedChat(OcRoomIds.pm(uid));
  bool get verified => _e2ee.verified(uid);
  Future<void> openSecurityCode() async {
    await _nav.navigateToSecurityCodeView(uid: uid);
    rebuildUi();
  }

  /// (the same chat as [openChat])
  String get _trRoom => chat.canEdit ? OcRoomIds.sup(uid) : OcRoomIds.pm(uid);
  bool get canTranslate => _translate.can(_trRoom);
  String? get translated => _translate.auto(_trRoom) ? t('tr.autoOn') : null;
  Future<void> openTranslate() async => _nav.navigateToTranslateLangView(room: _trRoom);
  Future<void> openWallpaper() async => _nav.navigateToWallpaperView(room: chat.canEdit ? OcRoomIds.sup(uid) : OcRoomIds.pm(uid));

  bool get showTimer => chat.hasTimer(OcRoomIds.pm(uid));
  String get timer => chat.timerLabel(chat.timerOf(OcRoomIds.pm(uid)));
  Future<void> openTimer() async => _nav.navigateToTimerView(room: OcRoomIds.pm(uid));

  ApiProfile? get profile => chat.profiles[uid];
  String get name => chat.nameOf(uid);

  /// "@ana_bello" (none for an old account the seed has not reached yet)
  String? get handle => (profile?.username ?? '').isEmpty ? null : '@${profile!.username}';

  String? get about => (profile?.about ?? '').trim().isEmpty ? null : profile!.about!.trim();
  String? get gradient => profile?.gradient ?? profile?.color;
  String? get photo => profile?.avatarUrl == null || profile!.avatarUrl!.isEmpty ? null : locator<ApiService>().fileUrl(profile!.avatarUrl!);
  bool get online => chat.isOnline(uid);
  OcRelation get relation => chat.relationOf(uid);
  ApiRoleBadge? get badge => profile?.badge;

  /// their answers that show as a badge in the group this was opened from
  List<String> get answers => chat.badgesOf(room, uid);

  /// online now / last seen …
  String get presence {
    if (relation == OcRelation.me) return '';
    if (online) return t('pm.onlineNow');
    final seen = chat.lastSeenOf(uid);
    if (seen == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(seen), now = DateTime.now();
    return t('chat.lastSeen', {'day': OcFormat.day(d, now, today: t('time.todayLower'), yesterday: t('time.yesterdayLower')), 'time': OcFormat.time(d)});
  }

  /// the pill under the name
  ({String text, bool good, bool bad})? get tag => switch (relation) {
        OcRelation.team => (text: t('app.officialTeam'), good: false, bad: false),
        OcRelation.chatting => (text: t('app.youChat'), good: true, bad: false),
        OcRelation.sent => (text: t('app.requestSent'), good: false, bad: false),
        OcRelation.received => (text: t('app.wantsToChat'), good: false, bad: false),
        OcRelation.blocked => (text: t('app.blocked'), good: false, bad: true),
        OcRelation.askFirst => (text: t('app.asksFirst'), good: false, bad: false),
        OcRelation.open => (text: t('app.anyoneCan'), good: false, bad: false),
        OcRelation.closed => (text: t('app.notTaking'), good: false, bad: false),
        _ => null,
      };

  /// the line on the card (D1 table)
  String? get cardText => switch (relation) {
        OcRelation.me => t('pm.you'),
        OcRelation.signedOut => t('pm.signInToChat', {'name': name}),
        OcRelation.cantPm => t('app.roleNoPm'),
        OcRelation.closed => t('pm.closedHint', {'name': name}),
        OcRelation.open => t('pm.openHint', {'name': name}),
        OcRelation.askFirst => t('pm.consentHint', {'name': name}),
        OcRelation.sent => t('pm.waiting', {'name': name}),
        OcRelation.blocked => t('app.blockedYou', {'name': name}),
        _ => null,
      };

  /// their note, when they asked me
  String? get theirNote {
    if (relation != OcRelation.received) return null;
    final n = chat.rels[uid]?.note?.trim();
    return n == null || n.isEmpty ? t('people.wantsToChat') : n;
  }

  // ---- actions ----
  // (nothing says "done": the page shows the new state itself, its chip and its card, like WhatsApp; only errors are told)
  Future<void> _guard(Future<void> Function() work) async {
    try {
      await runBusyFuture(work(), throwException: true);
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    }
  }

  void signIn() => _nav.navigateToSignInView();
  void close() => _nav.back();

  Future<void> openChat() => OcOpenChat.go(chat.canEdit ? OcRoomIds.sup(uid) : OcRoomIds.pm(uid));
  Future<void> messageTeam() => OcOpenChat.go(OcRoomIds.support);

  /// anyone can message them: the chat opens at once
  Future<void> message() async {
    var ok = false;
    await _guard(() async {
      await chat.requestChat(uid);
      ok = true;
    });
    if (ok) await openChat();
  }

  /// D2: the note (a dialog), then the request
  Future<void> askToChat() async {
    await locator<DialogService>().showCustomDialog(variant: DialogType.sendRequest, title: t('pm.send'), data: uid);
    rebuildUi();   // ("Request sent" shows on the page)
  }

  Future<void> cancelRequest() => _guard(() => chat.respond(uid, ApiChatRespondInputAction.cancel));
  Future<void> accept() => _guard(() => chat.respond(uid, ApiChatRespondInputAction.accept));
  Future<void> decline() => _guard(() => chat.respond(uid, ApiChatRespondInputAction.decline));
  Future<void> unblock() => _guard(() => chat.respond(uid, ApiChatRespondInputAction.unblock));

  Future<void> block() async {
    final ok = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('pm.blockConfirm', {'name': name}),
      mainButtonTitle: t('pm.block'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (ok?.confirmed == true) await _guard(() => chat.respond(uid, ApiChatRespondInputAction.block));
  }

  /// the picture, full screen
  void openPhoto() {
    if (photo != null) _nav.navigateToMediaViewerView(gallery: OcOnePhoto(url: photo!, title: name, closeLabel: t('md.close'), spots: spots), start: OcOnePhoto.id);
  }

  // ---- someone I chat with: the quick actions, our media, notifications (WhatsApp's contact page) ----
  bool get chatting => relation == OcRelation.chatting;
  String get _room => OcRoomIds.pm(uid);
  @override
  String get roomId => _room;
  bool get canCall => OcFeatures.calls && chatting;
  void voiceCall() => locator<CallService>().start(uid);
  void videoCall() => locator<CallService>().start(uid, video: true);

  /// the chat, with its search bar open
  Future<void> searchChat() => OcOpenChat.go(_room, searching: true);

  /// the photos and videos of our chat, newest first (what this phone holds)
  List<ApiMessage> get media => [for (final m in chat.messages(_room).reversed) if (canView(m) && !m.id.startsWith('local-')) m];

  @override
  void say(String text) => _notes.say(text);

  /// Its preview: the photo itself once it is here (an encrypted one comes by itself, when photos may), a video's or a waiting
  /// one's small copy until then.
  String? previewOf(ApiMessage m) => m.image != null && m.image!.url.isNotEmpty && photoLoads(m) ? photoUrl(m) : m.video != null ? videoFrame(m) : OcGif.of(m)?.url;

  /// the viewer is at this one: the strip goes there behind it
  final strip = ScrollController();
  static const thumb = 84.0, thumbGap = 6.0;
  @override
  void follow(String id) {
    final i = media.indexWhere((m) => OcRoomMedia.spotOf(m) == id);
    if (i >= 0 && strip.hasClients) {
      final at = strip.position, x = i * (thumb + thumbGap);
      if (x < at.pixels || x + thumb > at.pixels + at.viewportDimension) at.jumpTo((x - (at.viewportDimension - thumb) / 2).clamp(at.minScrollExtent, at.maxScrollExtent));
    }
    super.follow(id);
  }

  @override
  void dispose() {
    strip.dispose();
    super.dispose();
  }

  bool get muted => chat.mutedRooms.contains(_room);
  Future<void> setMuted(bool on) => _guard(() => chat.setMuted(_room, on));

  Color? badgeColor() {
    final c = badge?.color;
    return c == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c) ? null : Color(int.parse('FF${c.substring(1)}', radix: 16));
  }
}
