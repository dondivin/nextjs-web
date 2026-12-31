import 'dart:math' as math;

import 'package:flutter/widgets.dart' show Color, Matrix4, MatrixUtils, Offset, Rect, Size;

// What the photo editor and the story editor put on a photo or a video. Every place is kept on the picture itself, as it was
// picked (0–1 of its width and height, before any crop or turn): a crop or a turn moves the picture and what is on it together.

/// A line drawn with a finger.
class OcStroke {
  OcStroke({required this.color, required this.width});
  final Color color;

  /// 0–1 of the picture's width
  final double width;
  final points = <Offset>[];
}

/// Something placed by hand (a text, a sticker): its centre, size and turn change with the fingers.
abstract class OcPlaced {
  OcPlaced({this.at = const Offset(.5, .5), this.scale = 1, this.turn = 0});
  Offset at;

  /// 1: the size it has on the whole picture
  double scale;

  /// radians
  double turn;
}

/// Typed words: in their colour, or ([boxed]) on a box of it.
class OcTextLayer extends OcPlaced {
  OcTextLayer({this.text = '', required this.color, this.font = 'sans', this.boxed = false, this.size = 1, super.at, super.scale, super.turn});
  String text;
  Color color;
  String font;
  bool boxed;

  /// how big its letters were typed (1: ordinary); the lines break by it. Two fingers change [scale], lines and all.
  double size;
}

/// a sticker by its address
class OcStickerLayer extends OcPlaced {
  OcStickerLayer({required this.url, super.at, super.scale, super.turn});
  final String url;
}

/// an emoji
class OcEmojiLayer extends OcPlaced {
  OcEmojiLayer({required this.emoji, super.at, super.scale, super.turn});
  final String emoji;
}

/// C7c the crop: a part of the picture (0–1 of the turned picture) and quarter turns clockwise
class OcCrop {
  const OcCrop({this.rect = const Rect.fromLTWH(0, 0, 1, 1), this.turns = 0});
  final Rect rect;
  final int turns;

  OcCrop copyWith({Rect? rect, int? turns}) => OcCrop(rect: rect ?? this.rect, turns: turns ?? this.turns);
  bool get isNone => rect == const Rect.fromLTWH(0, 0, 1, 1) && turns % 4 == 0;

  /// [picture] as it stands after the turns
  Size turned(Size picture) => turns.isOdd ? picture.flipped : picture;

  /// the size, in the picture's own pixels, of the part that is kept
  Size kept(Size picture) {
    final t = turned(picture);
    return Size(rect.width * t.width, rect.height * t.height);
  }

  double aspect(Size picture) => kept(picture).aspectRatio;
}

/// Where a cropped picture is: the part that is kept fills [shown].
class OcEditPlace {
  OcEditPlace({required this.picture, required this.crop, required this.shown});

  /// as big as it goes in [room], in its middle
  factory OcEditPlace.within(Rect room, {required Size picture, required OcCrop crop}) =>
      OcEditPlace(picture: picture, crop: crop, shown: fit(crop.aspect(picture), room));

  static Rect fit(double aspect, Rect room) {
    final w = math.min(room.width, room.height * aspect);
    return Rect.fromCenter(center: room.center, width: w, height: w / aspect);
  }

  final Size picture;
  final OcCrop crop;
  final Rect shown;

  /// points on the screen for one pixel of the picture
  late final double k = shown.width / crop.kept(picture).width;

  /// the whole picture, not turned, at this size
  late final Size whole = picture * k;

  /// from the whole picture (at the size [whole]) to the screen
  late final Matrix4 matrix = () {
    final t = crop.turned(whole);
    final m = Matrix4.translationValues(shown.left - crop.rect.left * t.width, shown.top - crop.rect.top * t.height, 0);
    switch (crop.turns % 4) {
      case 1:
        m.translateByDouble(whole.height, 0, 0, 1);
      case 2:
        m.translateByDouble(whole.width, whole.height, 0, 1);
      case 3:
        m.translateByDouble(0, whole.width, 0, 1);
    }
    return m..rotateZ(crop.turns % 4 * math.pi / 2);
  }();
  late final Matrix4 _back = Matrix4.inverted(matrix);

  /// a place on the picture (0–1), on the screen
  Offset toScreen(Offset at) => MatrixUtils.transformPoint(matrix, Offset(at.dx * whole.width, at.dy * whole.height));

  /// a place on the screen, on the picture (0–1)
  Offset toPicture(Offset screen) {
    final p = MatrixUtils.transformPoint(_back, screen);
    return Offset(p.dx / whole.width, p.dy / whole.height);
  }

  /// what the picture is turned by, in radians
  double get turned => crop.turns % 4 * math.pi / 2;

  /// for something new: upright, in the middle of what is shown, as big as it would be on the whole picture
  ({Offset at, double scale, double turn}) get fresh => (at: toPicture(shown.center), scale: shown.width / whole.width, turn: -turned);
}
