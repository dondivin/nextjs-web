import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

/// A picture or a video by its address: a `file:` one (decrypted on this phone) or one on the server.
abstract final class OcMediaSource {
  static bool isFile(String url) => url.startsWith('file:');

  static ImageProvider image(String url) => isFile(url) ? FileImage(File.fromUri(Uri.parse(url))) : NetworkImage(url);

  static VideoPlayerController video(String url) =>
      isFile(url) ? VideoPlayerController.file(File.fromUri(Uri.parse(url))) : VideoPlayerController.networkUrl(Uri.parse(url));
}
