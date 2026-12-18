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
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// E7 Invite link: look (peek) · create · copy · make a new one · turn off.
class InviteLinkViewModel extends BaseViewModel with OcTexts {
  InviteLinkViewModel({required this.groupId});

  final String groupId;
  final _rooms = locator<RoomService>();
  final _toast = locator<ToastService>();

  String? token;
  bool loaded = false;

  String get name => locator<ChatService>().groupOf(OcRoomIds.group(groupId))?.name ?? '';
  String? get url => token == null ? null : _rooms.inviteUrl(token!);

  Future<void> _run(ApiRoomInviteInputAction a, {String? done}) async {
    try {
      token = await runBusyFuture(_rooms.inviteToken(groupId, a), throwException: true);
      if (done != null) _toast.show(done, kind: OcToastKind.ok);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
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
      if (!known || !e.offline) _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
    loaded = true;
    rebuildUi();
  }
  Future<void> create() => _run(ApiRoomInviteInputAction.get, done: t('rooms.inviteLinkCreated'));

  Future<void> copy() async {
    await Clipboard.setData(ClipboardData(text: url!));
    _toast.show(t('rooms.linkCopied'), kind: OcToastKind.ok);
  }

  Future<bool> _sure(String title, String button) async =>
      (await locator<DialogService>().showCustomDialog(variant: DialogType.confirm, title: title, mainButtonTitle: button, secondaryButtonTitle: t('search.cancel'), data: true))?.confirmed == true;

  Future<void> reset() async {
    if (await _sure(t('rooms.inviteLinkResetConfirm'), t('rooms.inviteLinkReset'))) await _run(ApiRoomInviteInputAction.reset, done: t('rooms.inviteLinkResetDone'));
  }

  Future<void> off() async {
    if (await _sure(t('rooms.inviteLinkOffConfirm'), t('rooms.inviteLinkOff'))) await _run(ApiRoomInviteInputAction.off, done: t('rooms.inviteLinkOffDone'));
  }
}
