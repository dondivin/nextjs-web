import 'package:flutter/material.dart';

import 'app/app.dialogs.dart';
import 'app/app.locator.dart';
import 'app/oc_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupLocator();
  setupDialogUi();
  runApp(const OcApp());
}
