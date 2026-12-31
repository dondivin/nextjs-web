import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../app/app.locator.dart';
import '../../services/api_service.dart';

/// A picture or a video by its address: a `file:` one (decrypted on this phone) or one on the server (asked with my sign-in when
/// it is ours: those of private chats are refused without it).
abstract final class OcMediaSource {
  static bool isFile(String url) => url.startsWith('file:');

  static ImageProvider image(String url) => isFile(url) ? FileImage(File.fromUri(Uri.parse(url))) : NetworkImage(url, headers: headers(url));

  static Map<String, String> headers(String url) => locator.isRegistered<ApiService>() ? locator<ApiService>().fileHeaders(url) : const {};

  static VideoPlayerController video(String url) =>
      isFile(url) ? VideoPlayerController.file(File.fromUri(Uri.parse(url))) : VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: headers(url));
}
