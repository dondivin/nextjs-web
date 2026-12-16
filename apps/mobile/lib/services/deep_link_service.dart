import 'dart:async';

import 'package:app_links/app_links.dart';

import '../app/app.locator.dart';
import '../ui/widgets/common/oc_toast.dart';
import 'config_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'toast_service.dart';

/// Links that open the app (Android App Links / iOS Universal Links on the website's address). Today: the sign-in
/// link of the code email, `https://<site>/signin#<id>.<secret>`, handed to the code screen (SessionService.openLink).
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

  /// a link opened the app
  void handle(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty || segments.last != 'signin' || uri.fragment.isEmpty) return;
    if (!locator<SessionService>().openLink(uri.toString())) {
      locator<ToastService>().show(locator<ConfigService>().t('auth.linkElsewhere'), kind: OcToastKind.info);
    }
  }
}
