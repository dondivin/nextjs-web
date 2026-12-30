import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Pictures made smaller by the phone itself (Pictures.kt, Pictures.swift): Flutter can only write PNG, which is several
/// times bigger for a photo.
abstract final class OcPictures {
  static const channel = MethodChannel('talkbie/pictures');

  /// [bytes] as a JPEG, its longest side at most [side]; null when the phone can't
  static Future<Uint8List?> jpeg(List<int> bytes, {int side = 2048, int quality = 85}) async {
    try {
      final out = await channel.invokeMethod<Uint8List>('jpeg', {'bytes': bytes is Uint8List ? bytes : Uint8List.fromList(bytes), 'side': side, 'quality': quality});
      return out == null || out.isEmpty ? null : out;
    } catch (_) {
      return null;   // (no phone, or not a picture)
    }
  }

  /// the most letters a preview may have: it travels inside the message, and a reply carries it on
  static const previewMost = 8000;

  /// A tiny copy of a photo, shown blurred until the photo is there (`data:image/…`); null when it can't be made.
  static Future<String?> preview(List<int> bytes) async {
    for (final (side, quality) in const [(160, 45), (96, 40)]) {
      final small = await jpeg(bytes, side: side, quality: quality);
      if (small == null) break;
      final out = 'data:image/jpeg;base64,${base64Encode(small)}';
      if (out.length <= previewMost) return out;
    }
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
      final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (w, h) => w >= h ? const ui.TargetImageSize(width: 40) : const ui.TargetImageSize(height: 40));
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      codec.dispose();
      final out = png == null ? null : 'data:image/png;base64,${base64Encode(png.buffer.asUint8List())}';
      return out == null || out.length > previewMost ? null : out;
    } catch (_) {
      return null;
    }
  }
}
