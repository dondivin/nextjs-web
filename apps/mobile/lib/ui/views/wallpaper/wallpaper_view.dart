import 'package:flutter/material.dart';

import '../../../app/app.locator.dart';
import '../../../services/chat_service.dart';
import '../../../services/config_service.dart';
import '../../widgets/common/widgets.dart';
import 'wall_picker.dart';

/// The wallpaper of one chat ([room]: from the person's or the group's page, or the chat list's menu), or of all of them
/// (Account).
class WallpaperView extends StatelessWidget {
  const WallpaperView({super.key, this.room});

  final String? room;

  @override
  Widget build(BuildContext context) {
    final t = locator<ConfigService>().t;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: t('app.back'),
      title: t('app.themeWall'),
      about: room == null ? null : locator<ChatService>().titleOf(room!),
      children: [WallPicker(room: room)],
    );
  }
}
