import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../models/photo_edit.dart';
import '../../services/api/generated/api_client.g.dart' show OcUpload;
import '../../services/config_service.dart';
import '../../services/media_service.dart';
import '../../services/menu_service.dart';
import '../../services/permission_service.dart';
import '../widgets/common/oc_message_menu.dart';
import '../widgets/common/oc_edit_picture.dart';

/// The picture of a person (Edit profile, the new-account step), or of a group or channel ([title]: what the menu is called):
/// library or camera, cropped to a square, made small. Null when cancelled at any step.
Future<OcUpload?> pickProfilePhoto({String? title}) async {
  String t(String k) => locator<ConfigService>().t(k);
  final from = await locator<MenuService>().show(
    title: title ?? t('profile.photoTitle'),
    closeLabel: t('md.close'),
    grid: true,
    actions: [
      OcMenuAction(id: 'library', label: t('profile.fromLibrary'), icon: Icons.photo_library_outlined),
      OcMenuAction(id: 'camera', label: t('profile.fromCamera'), icon: Icons.photo_camera_outlined),
    ],
  );
  if (from == null) return null;
  final camera = from == 'camera';
  // (the library picker of iOS 14+ and Android needs no permission; the camera does)
  if (camera && !await locator<PermissionFlow>().ensure(OcPermission.camera)) return null;
  final picked = await locator<MediaService>().pickPhoto(camera: camera);
  if (picked == null) return null;
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(picked.upload.bytes));
  final image = (await codec.getNextFrame()).image;
  try {
    final crop = await locator<NavigationService>().navigateToPhotoCropView(image: image, crop: const OcCrop(), square: true);
    if (crop is! OcCrop) return null;
    final png = await ocCropped(image, crop);
    if (png == null) return null;
    return OcUpload(bytes: png, filename: 'profile.png', contentType: 'image/png');
  } finally {
    image.dispose();
  }
}
