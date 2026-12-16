import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Motion of the design (board N1 Motion guide, tokens.json → motion). Every animation reads its numbers from here and
/// is skipped when the phone asks to reduce motion (`MediaQuery.disableAnimationsOf(context)`).
abstract final class OcMotion {
  /// cubic-bezier(.2,.8,.2,1): the one curve of the app
  static const curve = Cubic(.2, .8, .2, 1);

  /// a springy curve for things that land (bubbles, chips, toggles)
  static const springy = Cubic(.2, 1.3, .4, 1);
  static const press = Duration(milliseconds: 180);
  static const pressScale = .93;
  static const arrive = Duration(milliseconds: 600);
  static const arriveRise = 14.0;
  static const arriveStagger = Duration(milliseconds: 70);
  static const send = Duration(milliseconds: 500);

  /// a new message in the list: it rises and grows into its place
  static const pop = Duration(milliseconds: 240);
  static const popRise = 10.0;

  /// a button turning into another (the microphone and Send)
  static const swap = Duration(milliseconds: 180);
  static const sheet = Duration(milliseconds: 450);
  static const fade = Duration(milliseconds: 350);
  static const colour = Duration(milliseconds: 250);
  static const storyTimer = Duration(seconds: 5);
  static const nextStory = Duration(milliseconds: 550);
  static const sticker = Duration(milliseconds: 700);
  static const reactionBurst = Duration(milliseconds: 1600);
  static const auroraLoop = Duration(seconds: 14);
  static const shimmer = Duration(milliseconds: 1400);
  static const live = Duration(milliseconds: 1400);
}

/// Sizes and shapes (docs/MOBILE-APP-DESIGN.md §4.5). Base screen 390 × 844.
abstract final class OcShapes {
  /// the smallest thing a finger may tap
  static const tap = 44.0;

  /// the main pill button
  static const buttonHeight = 54.0;
  static const buttonRadius = 27.0;
  static const cardRadius = 22.0;
  static const softRadius = 16.0;
  static const fieldRadius = 16.0;
  static const chipRadius = 999.0;
  static const sheetRadius = 28.0;
  static const bubbleRadius = 20.0;

  /// the corner of a bubble next to its sender
  static const bubbleTail = 6.0;
  static const dockRadius = 30.0;
  static const switchWidth = 52.0;
  static const switchHeight = 32.0;

  static BorderRadius r(double v) => BorderRadius.all(Radius.circular(v));
}

/// Spacing: 4-point steps.
abstract final class OcSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// left/right margin of a screen
  static const screen = 20.0;
}
