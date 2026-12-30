import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../constants/oc_features.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/translate_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// D1 Person card: someone's name, picture and presence, and what I can do with them (by relation).
class PersonViewModel extends ReactiveViewModel with OcTexts {
  PersonViewModel({required this.uid});

  final String uid;
  final chat = locator<ChatService>();
  final _e2ee = locator<E2eeService>();
  final _nav = locator<NavigationService>();
  final _translate = locator<TranslateService>()..ready().ignore();
  final _toast = locator<ToastService>();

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
  // (no "done" toast: the page shows the new state itself, its chip and its card, like WhatsApp; only errors are told)
  Future<void> _guard(Future<void> Function() work) async {
    try {
      await runBusyFuture(work(), throwException: true);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  void signIn() => _nav.navigateToSignInView();
  void close() => _nav.back();

  Future<void> openChat() => _nav.replaceWithConversationView(roomId: chat.canEdit ? OcRoomIds.sup(uid) : OcRoomIds.pm(uid));
  Future<void> messageTeam() => _nav.replaceWithConversationView(roomId: OcRoomIds.support);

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
  final spots = OcMediaSpots();
  void openPhoto() {
    if (photo != null) _nav.navigateToMediaViewerView(gallery: OcOnePhoto(url: photo!, title: name, closeLabel: t('md.close'), spots: spots), start: OcOnePhoto.id);
  }

  // ---- someone I chat with: the quick actions, our media, notifications (WhatsApp's contact page) ----
  bool get chatting => relation == OcRelation.chatting;
  String get _room => OcRoomIds.pm(uid);
  bool get canCall => OcFeatures.calls && chatting;
  void voiceCall() => locator<CallService>().start(uid);
  void videoCall() => locator<CallService>().start(uid, video: true);

  /// the chat, with its search bar open
  Future<void> searchChat() => _nav.navigateToConversationView(roomId: _room, searchFor: '');

  /// the photos and videos of our chat, newest first (what this phone holds)
  List<ApiMessage> get media => [
        for (final m in chat.messages(_room).reversed)
          if ((m.image != null || m.video != null) && m.locked == null && m.expired == null && !m.id.startsWith('local-')) m,
      ];

  /// a picture of our chat: the chat, at that message
  Future<void> openMedia(ApiMessage m) => _nav.navigateToConversationView(roomId: _room, atMessage: m.id);

  bool get muted => chat.mutedRooms.contains(_room);
  Future<void> setMuted(bool on) => _guard(() => chat.setMuted(_room, on));

  Color? badgeColor() {
    final c = badge?.color;
    return c == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c) ? null : Color(int.parse('FF${c.substring(1)}', radix: 16));
  }
}
