import 'package:flutter/services.dart';

import '../models/video_cut.dart';
import 'api/oc_watch.dart';

/// A part of a video, made by the phone itself (Videos.kt, Videos.swift): the video_compress plugin's own cutting gives another
/// part than the one asked for.
abstract final class OcVideos {
  static const channel = MethodChannel('talkbie/videos');

  /// The part [cut] of the video at [path], in a file of its own; null: it can't be made. [small]: it was made smaller too.
  /// [onPart]: how far it is (0–1); [watch]: stopped before the end.
  static Future<({String path, bool small})?> cut(String path, OcVideoCut cut, {OcWatch? watch, void Function(double part)? onPart}) async {
    channel.setMethodCallHandler((c) async {
      if (c.method == 'part' && c.arguments is num) onPart?.call((c.arguments as num).toDouble().clamp(0.0, 1.0));
    });
    var going = true;
    watch?.stopped.then((_) {
      if (going) channel.invokeMethod<void>('stop').ignore();   // (the iPhone needs no stopping: it is there in a moment)
    }).ignore();
    try {
      final out = await channel.invokeMapMethod<String, Object?>('cut', {'path': path, 'from': cut.from, 'to': cut.to, 'mute': cut.mute});
      final made = out?['path'];
      return made is String ? (path: made, small: out?['small'] == true) : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } finally {
      going = false;
      channel.setMethodCallHandler(null);
    }
  }
}
