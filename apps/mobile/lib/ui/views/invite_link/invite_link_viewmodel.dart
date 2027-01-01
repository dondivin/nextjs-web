import 'dart:async';

import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

/// E7 Invite link: look (peek) · create · copy · make a new one · turn off.
class InviteLinkViewModel extends BaseViewModel with OcTexts {
  InviteLinkViewModel({required this.groupId});

  final String groupId;
  final _rooms = locator<RoomService>();
  final _notes = locator<PageNoteService>();

  String? token;
  bool loaded = false;

  ApiGroup? get _group => locator<ChatService>().groupOf(OcRoomIds.group(groupId));
  String get name => _group?.name ?? '';
  ApiGroupKind? get kind => _group?.kind;
  String? get url => token == null ? null : _rooms.inviteUrl(token!);

  Future<void> _run(ApiRoomInviteInputAction a) async {
    try {
      token = await runBusyFuture(_rooms.inviteToken(groupId, a), throwException: true);
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    }
    loaded = true;
    rebuildUi();
  }

  /// the link the phone kept shows at once; the server's answer replaces it, without a busy button
  /// (offline: the kept one stays, quietly)
  Future<void> load() async {
    final (known, kept) = await _rooms.keptInviteToken(groupId);
    if (known) {
      token = kept;
      loaded = true;
      rebuildUi();
    }
    try {
      token = await _rooms.inviteToken(groupId, ApiRoomInviteInputAction.peek);
    } on OcError catch (e) {
      if (!known || !e.offline) _notes.say(e.message ?? t('auth.err.generic'));
    }
    loaded = true;
    rebuildUi();
  }
  Future<void> create() => _run(ApiRoomInviteInputAction.get);

  Future<void> copy() async {
    await Clipboard.setData(ClipboardData(text: url!));
    copied = true;
    rebuildUi();
    _copied?.cancel();
    _copied = Timer(const Duration(seconds: 2), () {
      copied = false;
      rebuildUi();
    });
  }

  /// just copied: the button itself says it for a moment
  bool copied = false;
  Timer? _copied;

  @override
  void dispose() {
    _copied?.cancel();
    super.dispose();
  }

  Future<bool> _sure(String title, String button) async =>
      (await locator<DialogService>().showCustomDialog(variant: DialogType.confirm, title: title, mainButtonTitle: button, secondaryButtonTitle: t('search.cancel'), data: true))?.confirmed == true;

  Future<void> reset() async {
    if (await _sure(t('rooms.inviteLinkResetConfirm'), t('rooms.inviteLinkReset'))) await _run(ApiRoomInviteInputAction.reset);
  }

  Future<void> off() async {
    if (await _sure(t('rooms.inviteLinkOffConfirm'), t('rooms.inviteLinkOff'))) await _run(ApiRoomInviteInputAction.off);
  }
}
