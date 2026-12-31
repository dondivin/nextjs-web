import 'package:flutter/foundation.dart';

import '../widgets/common/oc_moving.dart';
import 'oc_media_spots.dart';

/// One photo or video of a gallery.
@immutable
class OcShot {
  const OcShot({required this.id, this.video = false, this.url, this.thumb, this.frame, this.sharp = false, this.width = 0, this.height = 0, this.length, this.title, this.subtitle, this.caption, this.canSave = false});

  /// what it is called in the page's [OcMediaSpots]
  final String id;
  final bool video;

  /// a photo's address (http or file); null: it has to be brought first, as every video ([OcGallery.bring])
  final String? url;

  /// a small copy (`data:`), blurred on the whole screen; [sharp]: it is the photo itself
  final String? thumb;

  /// a video that is on the phone: its sharp picture, as its bubble shows it (`file:`)
  final String? frame;
  final bool sharp;
  final int width, height;

  /// a video: "0:12 · 3.4 MB"
  final String? length;

  /// who sent it, when, and what was written with it
  final String? title, subtitle, caption;
  final bool canSave;
}

/// What the viewer shows and slides through, newest first, and the page it stands on: that page follows ([show]), so that
/// closing goes back to the place of the one on screen.
abstract class OcGallery extends ChangeNotifier {
  OcMediaSpots get spots;
  List<OcShot> get shots;

  /// there may be older ones; [older] brings them
  bool get more => false;
  Future<void> older() async {}

  /// the viewer is at [id] now: the page behind goes there
  void show(String id) {}

  /// Bring [s] to the phone: where it is then (a photo's address, a video's file); null: it was stopped. Throws when it can't be
  /// had.
  Future<String?> bring(OcShot s) async => s.url;

  /// its file on its way
  OcMoving? moving(OcShot s) => null;

  String get closeLabel;
  String? get saveLabel => null;
  String? get savedLabel => null;
  String? get saveFailedLabel => null;
  String? get playLabel => null;
  String? get pauseLabel => null;

  /// "Couldn't download it. Tap to try again."
  String? get failedLabel => null;
}

/// A gallery of one photo that is already there (someone's or a group's picture).
class OcOnePhoto extends OcGallery {
  OcOnePhoto({required String url, required this.closeLabel, String? title, OcMediaSpots? spots})
      : spots = spots ?? OcMediaSpots(),
        shots = [OcShot(id: id, url: url, title: title, width: 1, height: 1)];
  static const id = 'photo';

  @override
  final OcMediaSpots spots;
  @override
  final List<OcShot> shots;
  @override
  final String closeLabel;
}
