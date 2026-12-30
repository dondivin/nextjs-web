import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:talkbie/firebase_options.dart';

import 'app/app.dialogs.dart';
import 'app/app.locator.dart';
import 'app/oc_app.dart';
import 'services/app_lock_service.dart';
import 'services/live_service.dart';
import 'services/notice_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
);
  await setupLocator();
  setupDialogUi();
  if (!await locator<NoticeService>().begin()) {
    // (started without its screen, to send a reply written in a notification)
    locator<LiveService>().startedOffScreen();
    locator<AppLockService>().startedOffScreen();
  }
  await locator<AppLockService>().restore();   // (known before the first screen)
  runApp(const OcApp());
}
