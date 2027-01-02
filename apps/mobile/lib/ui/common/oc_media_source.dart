import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../services/picture_service.dart';

/// A picture or a video by its address. What is shown is a file of this phone (`file:`); a picture with a web address (someone's, a
/// sticker) is downloaded once and kept (PictureService, which asks our server with my sign-in). Nothing is streamed.
abstract final class OcMediaSource {
  static bool isFile(String url) => url.startsWith('file:');

  static ImageProvider image(String url) => isFile(url) ? FileImage(File.fromUri(Uri.parse(url))) : OcKeptPicture(url, side: 1600);

  /// [url]: a file of this phone
  static VideoPlayerController video(String url) => VideoPlayerController.file(File.fromUri(Uri.parse(url)));
}
