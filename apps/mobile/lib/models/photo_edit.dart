import 'dart:ui';

/// C7 Photo editor: what is drawn over a photo. Positions are 0–1 of the (cropped) picture, so they stay put when the
/// picture is drawn at another size (on screen, then at full size when sent).
sealed class OcLayer {
  OcLayer();
}

/// a line drawn with a finger
class OcStroke extends OcLayer {
  OcStroke({required this.color, required this.width});
  final Color color;

  /// 0–1 of the picture's width
  final double width;
  final points = <Offset>[];
}

/// something placed and moved by hand (a text, a sticker): centre, size and turn
abstract class OcPlaced extends OcLayer {
  OcPlaced({this.center = const Offset(.5, .5), this.scale = 1, this.rotation = 0});
  Offset center;
  double scale;

  /// radians
  double rotation;
}

/// "Row F!" in a pill
class OcTextLayer extends OcPlaced {
  OcTextLayer({required this.text, required this.color, super.center, super.scale, super.rotation});
  String text;
  Color color;
}

/// a sticker by its address
class OcStickerLayer extends OcPlaced {
  OcStickerLayer({required this.url, super.center, super.scale, super.rotation});
  final String url;
}

/// an emoji
class OcEmojiLayer extends OcPlaced {
  OcEmojiLayer({required this.emoji, super.center, super.scale, super.rotation});
  final String emoji;
}

/// C7c the crop: a part of the picture (0–1 of the turned picture) and quarter turns clockwise
class OcCrop {
  const OcCrop({this.rect = const Rect.fromLTWH(0, 0, 1, 1), this.turns = 0});
  final Rect rect;
  final int turns;

  OcCrop copyWith({Rect? rect, int? turns}) => OcCrop(rect: rect ?? this.rect, turns: turns ?? this.turns);
  bool get isNone => rect == const Rect.fromLTWH(0, 0, 1, 1) && turns % 4 == 0;
}
