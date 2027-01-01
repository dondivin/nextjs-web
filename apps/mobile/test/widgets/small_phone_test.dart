// Every page on the smallest phone (320 × 568), with the real fonts: nothing may run out of its place.
// To look at them: SMALL=/some/folder W=360 H=740 [BIG=1.3] [FR=/a/config.json] flutter test test/widgets/small_phone_test.dart
// ignore_for_file: directives_ordering
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/account/account_view.dart';
import 'package:talkbie/ui/views/app_lock/app_lock_view.dart';
import 'package:talkbie/ui/views/appearance/appearance_view.dart';
import 'package:talkbie/ui/views/archived/archived_view.dart';
import 'package:talkbie/ui/views/backup/backup_view.dart';
import 'package:talkbie/ui/views/backup_password/backup_password_view.dart';
import 'package:talkbie/ui/views/blocked/blocked_view.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/chat_unavailable/chat_unavailable_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/data_storage/data_storage_view.dart';
import 'package:talkbie/ui/views/delete_account/delete_account_view.dart';
import 'package:talkbie/ui/views/edit_profile/edit_profile_view.dart';
import 'package:talkbie/ui/views/find_groups/find_groups_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/invite_link/invite_link_view.dart';
import 'package:talkbie/ui/views/invite_people/invite_people_view.dart';
import 'package:talkbie/ui/views/join_link/join_link_view.dart';
import 'package:talkbie/ui/views/join_questions/join_questions_view.dart';
import 'package:talkbie/ui/views/language/language_view.dart';
import 'package:talkbie/ui/views/last_seen/last_seen_view.dart';
import 'package:talkbie/ui/views/link_waiting/link_waiting_view.dart';
import 'package:talkbie/ui/views/new_call/new_call_view.dart';
import 'package:talkbie/ui/views/new_chat/new_chat_view.dart';
import 'package:talkbie/ui/views/notification_settings/notification_settings_view.dart';
import 'package:talkbie/ui/views/permission/permission_view.dart';
import 'package:talkbie/ui/views/person/person_view.dart';
import 'package:talkbie/ui/views/poll_new/poll_new_view.dart';
import 'package:talkbie/ui/views/remove_room/remove_room_view.dart';
import 'package:talkbie/ui/views/requests/requests_view.dart';
import 'package:talkbie/ui/views/restore_backup/restore_backup_view.dart';
import 'package:talkbie/ui/views/channel_form/channel_form_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/views/new_group/new_group_view.dart';
import 'package:talkbie/ui/views/room_members/room_members_view.dart';
import 'package:talkbie/ui/views/room_space/room_space_view.dart';
import 'package:talkbie/ui/views/saved/saved_view.dart';
import 'package:talkbie/ui/views/search/search_view.dart';
import 'package:talkbie/ui/views/security/security_view.dart';
import 'package:talkbie/ui/views/sign_in/sign_in_view.dart';
import 'package:talkbie/ui/views/sign_in_code/sign_in_code_view.dart';
import 'package:talkbie/ui/views/sign_in_devices/sign_in_devices_view.dart';
import 'package:talkbie/ui/views/sign_in_password/sign_in_password_view.dart';
import 'package:talkbie/ui/views/sign_up/sign_up_view.dart';
import 'package:talkbie/ui/views/story_post/story_post_view.dart';
import 'package:talkbie/ui/views/story_privacy/story_privacy_view.dart';
import 'package:talkbie/ui/views/take_break/take_break_view.dart';
import 'package:talkbie/ui/views/terms/terms_view.dart';
import 'package:talkbie/ui/views/timer/timer_view.dart';
import 'package:talkbie/ui/views/translate_lang/translate_lang_view.dart';
import 'package:talkbie/ui/views/two_step/two_step_view.dart';
import 'package:talkbie/ui/views/update_required/update_required_view.dart';
import 'package:talkbie/ui/views/voice_lang/voice_lang_view.dart';
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart';
import 'package:talkbie/ui/views/welcome/welcome_view.dart';
import 'package:talkbie/ui/views/who_can_message/who_can_message_view.dart';
import 'package:talkbie/ui/views/contact_pick/contact_pick_view.dart';
import 'package:talkbie/ui/views/place_send/place_send_view.dart';
import 'package:talkbie/ui/views/place_view/place_view_view.dart';
import 'package:talkbie/models/place.dart';
import 'package:talkbie/ui/views/security_code/security_code_view.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/ui/views/photo_editor/photo_editor_view.dart';
import '../helpers/oc_test_services.dart' show fixture;
import '../viewmodels/photo_editor_test.dart' show png;
import '../viewmodels/groups_test.dart' show member, gid, other, channelId;
import '../tool/render_store_test.dart' show loadFonts;
import 'dart:ui' as ui;

const ben = '6b1e9be452f3730f6bbe9bf2';
late OcPickedPhoto photo;
final pages = <String, Widget Function()>{
  'welcome': () => const WelcomeView(),
  'signin': () => const SignInView(),
  'code': () => const SignInCodeView(),
  'devices': () => const SignInDevicesView(),
  'password': () => const SignInPasswordView(),
  'signup': () => const SignUpView(),
  'terms': () => const TermsView(),
  'linkwait': () => const LinkWaitingView(),
  'offline': () => const ChatUnavailableView(offline: true),
  'update': () => const UpdateRequiredView(current: '1.0.0'),
  'chats': () => const ChatListView(),
  'account': () => const AccountView(),
  'applock': () => const AppLockView(),
  'theme': () => const AppearanceView(),
  'bubbles': () => const AppearanceView(chats: true),
  'wallpaper': () => const WallpaperView(),
  'language': () => const LanguageView(),
  'whocan': () => const WhoCanMessageView(),
  'lastseen': () => const LastSeenView(),
  'storypriv': () => const StoryPrivacyView(),
  'requests': () => const RequestsView(),
  'blocked': () => const BlockedView(),
  'security': () => const SecurityView(),
  'twostep': () => const TwoStepView(),
  'saved': () => const SavedView(),
  'archived': () => const ArchivedView(),
  'backup': () => const BackupView(),
  'backuppw': () => const BackupPasswordView(),
  'restore': () => const RestoreBackupView(start: true),
  'notif': () => const NotificationSettingsView(),
  'storage': () => const DataStorageView(),
  'break': () => const TakeBreakView(),
  'delete': () => const DeleteAccountView(),
  'editprofile': () => const EditProfileView(),
  'permcam': () => const PermissionView(kind: OcPermission.camera),
  'permoff': () => const PermissionView(kind: OcPermission.notifications, denied: true),
  'newchat': () => const NewChatView(),
  'newcall': () => const NewCallView(),
  'search': () => const SearchView(),
  'findgroups': () => const FindGroupsView(),
  'groupinfo': () => const GroupInfoView(groupId: gid),
  'groupother': () => const GroupInfoView(groupId: other),
  'joinq': () => const JoinQuestionsView(groupId: other),
  'grouppeople': () => const NewGroupView(),
  'groupnew': () => const GroupFormView(people: [ben]),
  'groupedit': () => const GroupFormView(groupId: gid),
  'channelnew': () => const ChannelFormView(),
  'channeledit': () => const ChannelFormView(groupId: channelId),
  'members': () => const RoomMembersView(groupId: gid),
  'invitepeople': () => const InvitePeopleView(groupId: gid),
  'invitelink': () => const InviteLinkView(groupId: gid),
  'joinlink': () => const JoinLinkView(token: 'tok12345'),
  'securitycode': () => const SecurityCodeView(uid: ben),
  'place': () => const PlaceSendView(room: 'g:$gid'),
  'placeview': () => const PlaceViewView(place: OcPlace(lat: 48.8584, lng: 2.2945, acc: 40, name: 'Champ de Mars, Paris'), from: 'Ben'),
  'contact': () => const ContactPickView(room: 'g:$gid'),
  'answers': () => const JoinQuestionsView(groupId: other, edit: true),
  'wallpaperof': () => const WallpaperView(room: 'g:$gid'),
  'findgroups2': () => const FindGroupsView(channels: false),
  'sent': () => const RequestsView(sent: true),
  'remove': () => const RemoveRoomView(groupId: gid),
  'person': () => const PersonView(uid: ben),
  'poll': () => const PollNewView(room: 'lounge'),
  'timer': () => const TimerView(room: 'g:$gid'),
  'translate': () => const TranslateLangView(room: 'g:$gid'),
  'voicelang': () => const VoiceLangView(),
  'storytext': () => const StoryPostView(),
  'photoeditor': () => PhotoEditorView(photo: photo, canOnce: true, to: 'Away Days'),
  'lounge': () => const ConversationView(roomId: 'lounge'),
  'groupchat': () => const ConversationView(roomId: 'g:$gid'),
  'space': () => const RoomSpaceView(room: 'lounge'),
};

void main() {
  final e = Platform.environment, out = e['SMALL'], w = double.parse(e['W'] ?? '320'), h = double.parse(e['H'] ?? '568'), big = double.parse(e['BIG'] ?? '1');
  testWidgets('every page fits on the smallest phone', (tester) async {
    final wrong = <String>[];
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await loadFonts();
      photo = await png();
      final server = await member();
      server.on('/chat-api/config', (_) => {...fixture('config_en.json'), 'siteUrl': 'https://talkbie.test'});
      await locator<ConfigService>().load();
      if (e['FR'] case final fr?) {
        final j = jsonDecode(File(fr).readAsStringSync()) as Map<String, Object?>..['siteUrl'] = 'https://talkbie.test';
        server.on('/chat-api/config', (_) => j);
        await locator<ConfigService>().load(locale: 'fr');
      }
      server.on('/chat-api/auth-start', (_) => {'ok': true, 'id': 'c', 'token': 't', 'via': 'device', 'email': 'a***@talkbie.test', 'expiresAt': 4102444800000, 'resendIn': 30, 'device': {'name': 'Pixel 8'}});
      await locator<SessionService>().startCode('ana@talkbie.test');
    });
    for (final p in pages.entries) {
      final log = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => log.add('ERR ${d.exceptionAsString().split('\n').first}');
      try {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: MediaQuery(
          data: MediaQueryData(size: Size(w, h), padding: const EdgeInsets.only(top: 20), disableAnimations: true, textScaler: TextScaler.linear(big)),
          child: MaterialApp(navigatorKey: StackedService.navigatorKey, key: ValueKey(p.key), debugShowCheckedModeBanner: false, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)), home: p.value()),
        )));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await tester.pump(const Duration(milliseconds: 150));
        }
        for (final r in out == null ? const <RenderParagraph>[] : tester.allRenderObjects.whereType<RenderParagraph>()) {
          if (r.hasSize && r.didExceedMaxLines) log.add('CUT "${r.text.toPlainText().replaceAll('\n', ' ')}"');
        }
        if (out != null) {
          await tester.runAsync(() async {
          final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 1.5);
          File('$out/${p.key}.png')..createSync(recursive: true)..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
        }
      } catch (x) {
        log.add('FAILED $x'.split('\n').first);
      }
      FlutterError.onError = old;
      tester.takeException();
      wrong.addAll([for (final x in log) if (!x.startsWith('CUT')) '${p.key}: $x']);
      // ignore: avoid_print
      if (out != null && log.isNotEmpty) print('## ${p.key}: ${log.toSet().join(' | ')}');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 90));
    expect(wrong, isEmpty);
  });
}
