import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/utils/web.dart';
import 'package:talkbie/ui/views/sign_up/sign_up_view.dart';
import 'package:talkbie/constants/oc_env.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/account/account_view.dart';
import 'package:talkbie/ui/views/app_lock/app_lock_view.dart';
import 'package:talkbie/ui/views/appearance/appearance_view.dart';
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart';
import 'package:talkbie/ui/views/edit_profile/edit_profile_view.dart';
import 'package:talkbie/ui/views/edit_profile/edit_profile_viewmodel.dart';
import 'package:talkbie/ui/views/language/language_view.dart';
import 'package:talkbie/ui/views/last_seen/last_seen_view.dart';
import 'package:talkbie/ui/views/notification_settings/notification_settings_view.dart';
import 'package:talkbie/ui/views/who_can_message/who_can_message_view.dart';
import 'package:talkbie/utils/validators.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  return s.server;
}

void main() {
  test('the chat look: kept on the phone, read back, bad values fall back', () async {
    await member();
    final theme = locator<ThemeService>();
    await theme.setLook(const OcChatLook(bubble: OcBubbleShape.pill, textScale: 1.2, wall: OcWall.pattern(OcWallpaper.dots), dimAtNight: false, font: OcChatFont.readable));
    expect(OcChatLook.fromJson({'b': 'pill', 's': 1.2, 'w': 'dots', 'd': false, 'f': 'readable'}), theme.look);
    expect(locator<StorageService>().read(OcStorageKeys.look), contains('pill'));
    expect(ThemeService().look.bubble, OcBubbleShape.pill, reason: 'a new start reads it back');
    expect(OcChatLook.fromJson({'b': 'weird', 's': 9}).textScale, OcChatLook.maxScale);
    expect(theme.theme.extension<OcTheme>()!.look.font, OcChatFont.readable);
  });

  test('privacy, lock-screen text and profile reach the server and the app at once', () async {
    final server = await member();
    server.on('/chat-api/pm-policy', (b) => {'ok': true, 'policy': b['policy']});
    server.on('/chat-api/push-prefs', (b) => {'ok': true, 'preview': b['preview'] ?? true, 'muted': <String>[]});
    server.on('/chat-api/profile', (_) => {'ok': true});
    final chat = locator<ChatService>();
    await chat.setPmPolicy(ApiMePmPolicy.nobody);
    expect(chat.pmPolicy, ApiMePmPolicy.nobody);
    await chat.setLockText(false);
    expect(chat.lockText, isFalse);
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/push-prefs').$2, {'preview': false});
    final m = EditProfileViewModel()..field('name').text = '  Ana   Two ';
    await m.save();
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/profile').$2['name'], 'Ana Two');
    expect(locator<SessionService>().name, 'Ana Two');
    expect(chat.profiles[ana]!.name, 'Ana Two');
  });

  test('a name the server refuses goes under the field', () async {
    final server = await member();
    server.fail('/chat-api/profile', 400, t('auth.err.nameTaken'));
    final m = EditProfileViewModel()..field('name').text = 'Ben Test';
    await m.save();
    expect(m.errors['name'], t('auth.err.nameTaken'));
  });

  test('@username and about are sent at once; a taken @username goes under its field', () async {
    final server = await member();
    server.on('/chat-api/profile', (_) => {'ok': true});
    final chat = locator<ChatService>();
    final m = EditProfileViewModel()
      ..field('username').text = '@Ana_Two'
      ..field('about').text = ' Football and coffee ';
    await m.save();
    final sent = server.calls.where((c) => c.$1 == '/chat-api/profile').map((c) => c.$2).toList();
    expect(sent.first, {'username': 'ana_two', 'about': 'Football and coffee'});
    expect(chat.profiles[ana]!.username, 'ana_two');
    expect(chat.profiles[ana]!.about, 'Football and coffee');

    server.fail('/chat-api/profile', 400, t('auth.err.usernameTaken'));
    final again = EditProfileViewModel()..field('username').text = 'ben_k';
    await again.save();
    expect(again.errors['username'], t('auth.err.usernameTaken'));

    final bad = EditProfileViewModel()..field('username').text = '1x';
    await bad.save();
    expect(bad.errors['username'], t('auth.err.handle'), reason: 'checked on the phone first');
  });

  test('a ready-made @username: letters of the name, no accents, three digits', () {
    expect(OcValidators.suggestUsername('Ana Bélo', digits: 482), 'ana_belo_482');
    expect(OcValidators.suggestUsername('  Jo ', digits: 100), 'talkbie_100', reason: 'too short: the app name');
    expect(OcValidators.username(OcValidators.suggestUsername('Zoë-Marie Okonkwo-Adeyemi')), isNull);
    expect(OcValidators.username('@Ben_K'), isNull);
    expect(OcValidators.username('ab'), 'auth.err.handle');
    expect(OcValidators.username('9lives'), 'auth.err.handle');
  });

  testWidgets('Settings has Story privacy under Privacy; tapping it opens the story privacy page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await member();
    });
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const AccountView()),
    ));
    await tester.pump();
    final row = find.text(locator<ConfigService>().t('stories.privacy'));
    await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(row);
    await tester.pump();
    expect((locator<NavigationService>() as FakeNavigation).last, contains('/story-privacy-view'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the privacy policy is one tap away in Settings and at sign-up, in the app’s language', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    OcWeb.fake = (u) async {
      opened.add('$u');
      return true;
    };
    addTearDown(() => OcWeb.fake = null);
    await tester.runAsync(() async {
      await member();
    });
    for (final page in [const AccountView(), const SignUpView()]) {
      await tester.pumpWidget(MediaQuery(
        key: ValueKey(page.runtimeType),
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: page),
      ));
      await tester.pump();
      final row = find.text(t('app.privacyPolicy'));
      await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
    }
    expect(opened, List.filled(2, '${OcEnv.productionSite}/en/privacy'), reason: 'the server names no website here: the real one');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every settings screen builds in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await member();
    });
    final screens = <Widget>[
      const AccountView(),
      const EditProfileView(),
      const WhoCanMessageView(),
      const LastSeenView(),
      const AppLockView(),
      const NotificationSettingsView(),
      const AppearanceView(),
      const AppearanceView(chats: true),
      const WallpaperView(),
      const LanguageView(),
    ];
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in screens) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style, look: const OcChatLook(wall: OcWall.pattern(OcWallpaper.stripes), bubble: OcBubbleShape.square)), home: s),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${s.runtimeType} $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('notifications: words only when they can\'t reach this phone, a way to allow them only when the phone says no', () async {
    final server = await member();
    final perms = locator<PermissionService>() as FakePermissions;
    var m = NotificationSettingsViewModel();
    await m.init();
    expect(m.reachable, isFalse, reason: 'this server sends none to phones');
    expect(m.allowed, isNull);
    m.dispose();
    server.on('/chat-api/config', (_) => {...fixture('config_en.json'), 'push': {'web': null, 'native': ['fcm']}});
    await locator<ConfigService>().load();
    m = NotificationSettingsViewModel();
    await m.init();
    expect((m.reachable, m.allowed), (true, true), reason: 'they work: the page says nothing');
    perms.states[OcPermission.notifications] = OcPermissionState.blocked;
    m.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(m.allowed, isFalse, reason: 'turned off in the phone\'s settings meanwhile');
    perms.states[OcPermission.notifications] = OcPermissionState.granted;
    await m.allow();
    expect(m.allowed, isTrue);
    m.dispose();
  });
}
