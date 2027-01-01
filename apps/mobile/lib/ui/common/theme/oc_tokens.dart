import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Motion of the design (board N1 Motion guide, tokens.json → motion). Every animation reads its numbers from here and
/// is skipped when the phone asks to reduce motion (`MediaQuery.disableAnimationsOf(context)`).
abstract final class OcMotion {
  /// cubic-bezier(.2,.8,.2,1): the one curve of the app
  static const curve = Cubic(.2, .8, .2, 1);

  /// a springy curve for things that land (bubbles, chips, toggles): a little past its place, once. Never
  /// `Curves.elasticOut`: in the short times used here its waves are a shake.
  static const springy = Cubic(.2, 1.3, .4, 1);

  /// the next page pushing this one out, a whole screen wide (`OcPushTransitions`), and coming back. A softer start than
  /// [curve]: over that distance its first frame would already be a jump. The iPhone's own curve for pages.
  static const page = Duration(milliseconds: 400);
  static const pageBack = Duration(milliseconds: 340);
  static const pageCurve = Curves.fastEaseInToSlowEaseOut;

  /// the long-press menu: what was pressed lifts to its place, and goes back. It starts softly and lands softly, both ways:
  /// a curve alone runs backwards on the way back (it waits, then is gone), so the way back has its own.
  static const lift = Duration(milliseconds: 360);
  static const drop = Duration(milliseconds: 300);
  static const ease = Curves.fastOutSlowIn;
  static const easeBack = FlippedCurve(Curves.fastOutSlowIn);
  static const press = Duration(milliseconds: 180);
  static const pressScale = .93;

  /// the most a pressed thing gets smaller, in points: a wide button or row doesn't visibly shrink away from its edges
  static const pressMost = 8.0;
  static const arrive = Duration(milliseconds: 600);
  static const arriveRise = 14.0;
  static const arriveStagger = Duration(milliseconds: 70);
  static const send = Duration(milliseconds: 500);

  /// a new message in the list: the chat moves up for it while it grows into its place
  static const pop = Duration(milliseconds: 240);
  static const popFrom = .94;

  /// the ring of a file on its way: from one amount to the next; once round when the amount isn't known
  static const ring = Duration(milliseconds: 300);
  static const ringTurn = Duration(milliseconds: 1100);

  /// a photo growing out of the chat to the whole screen, and going back to its place
  static const flyOut = Duration(milliseconds: 340);
  static const flyBack = Duration(milliseconds: 300);

  /// a button turning into another (the microphone and Send)
  static const swap = Duration(milliseconds: 180);

  /// back from the crop page: the picture closes in on the part that was kept; a quarter turn
  static const zoom = Duration(milliseconds: 380);
  static const turn = Duration(milliseconds: 280);

  /// a piece of a list coming (its room opens) and going (`OcComing`)
  static const come = Duration(milliseconds: 380);
  static const go = Duration(milliseconds: 300);

  /// something making room for the next thing
  static const leave = Duration(milliseconds: 90);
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
