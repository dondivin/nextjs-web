import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import 'break_service.dart';
import 'call_service.dart';
import 'config_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'page_note_service.dart';

/// Links that open the app (Android App Links / iOS Universal Links on the website's address):
/// - the sign-in link of the code email, `https://<site>/signin#<id>.<secret>`, handed to the code screen (SessionService.openLink);
/// - a group's invite link, `https://<site>/<lang>/chat/join-<token>`: its join page, once someone is signed in and the chats are up.
class DeepLinkService {
  /// the links the phone opens the app with (the first one too); tests replace it
  static Stream<Uri> Function() source = () => AppLinks().uriLinkStream;

  StreamSubscription<Uri>? _sub;

  void start() {
    try {
      _sub ??= source().listen(handle, onError: (Object e) => locator<LoggerService>().warn('links: not followed', e));
    } catch (e) {
      locator<LoggerService>().warn('links: not followed', e);
    }
  }

  static final _join = RegExp(r'^join-([\w-]{6,})$');

  /// the token of an invite link, null for any other address
  static String? inviteOf(Uri uri) {
    final at = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return at.length < 2 || at[at.length - 2] != 'chat' ? null : _join.firstMatch(at.last)?.group(1);
  }

  /// an invite link on our own website (one written in a chat): its token
  static String? ownInviteOf(Uri uri) {
    final site = Uri.tryParse(locator<ConfigService>().config?.siteUrl ?? '')?.host ?? '';
    return site.isNotEmpty && uri.host == site ? inviteOf(uri) : null;
  }

  String? _invite;
  bool _home = false;

  /// the chat list is up (StartService): an invite link that was waiting for it opens
  void home() {
    _home = true;
    _openInvite();
  }

  void signedOut() => _home = false;

  void _openInvite() {
    final token = _invite;
    if (token == null || !_home || !locator<SessionService>().signedIn || locator<BreakService>().on) return;
    _invite = null;
    final nav = locator<NavigationService>();
    if (!locator<CallService>().busy) nav.popUntil((r) => r.isFirst);
    unawaited(nav.navigateToJoinLinkView(token: token));
  }

  /// a link opened the app
  void handle(Uri uri) {
    if (inviteOf(uri) case final token?) {
      _invite = token;
      return _openInvite();
    }
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty || segments.last != 'signin' || uri.fragment.isEmpty) return;
    if (!locator<SessionService>().openLink(uri.toString())) {
      locator<PageNoteService>().say(locator<ConfigService>().t('auth.linkElsewhere'), problem: false);
    }
  }
}
