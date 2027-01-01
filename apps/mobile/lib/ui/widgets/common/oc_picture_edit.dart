import 'package:flutter/material.dart';

import '../../common/theme/oc_tokens.dart';
import 'oc_button.dart';
import 'oc_pressable.dart';

/// The picture of a person, a group or a channel, where it is changed (Edit profile, a new group, its settings): the
/// picture, which opens the choice too, and its buttons under it.
class OcPictureEdit extends StatelessWidget {
  const OcPictureEdit({super.key, required this.picture, required this.has, required this.add, required this.change, required this.remove, this.onPick, this.onRemove, this.busy = false, this.more = const []});

  /// the avatar
  final Widget picture;

  /// there is a photo (else the initials on their colour)
  final bool has;

  /// the words of the buttons
  final String add, change, remove;
  final VoidCallback? onPick, onRemove;

  /// on its way to the server
  final bool busy;

  /// other buttons while there is no photo (other colours)
  final List<Widget> more;

  @override
  Widget build(BuildContext context) => Column(children: [
        OcPressable(
          onTap: busy ? null : onPick,
          label: has ? change : add,
          child: Stack(clipBehavior: Clip.none, children: [
            picture,
            if (busy) const Positioned.fill(child: Center(child: CircularProgressIndicator.adaptive())),
          ]),
        ),
        const SizedBox(height: OcSpace.l),
        Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, alignment: WrapAlignment.center, children: [
          OcButton(key: const Key('picture-pick'), label: has ? change : add, icon: Icons.photo_camera_outlined, kind: OcButtonKind.soft, onTap: busy ? null : onPick),
          if (!has) ...more,
          if (has) OcButton(key: const Key('picture-remove'), label: remove, kind: OcButtonKind.plain, onTap: busy ? null : onRemove),
        ]),
      ]);
}
