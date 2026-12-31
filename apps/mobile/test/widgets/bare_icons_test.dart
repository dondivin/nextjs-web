// Icons are bare: no circle, tile or tint behind them (the owner's rule; "this UI isn't in our rules", 2026-12-31). A circle is only for
// something to press or a mark that is on or off. This reads the code: a box with a colour that holds nothing but an icon must be listed here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// file → how many such boxes, and what they are
const _fine = {
  'views/call/call_view.dart': (1, 'button: turn the camera'),
  'views/chat_list/chat_list_view.dart': (1, 'button: + on my story'),
  'views/emoji_tray/emoji_tray.dart': (1, 'the open section of the emoji'),
  'views/photo_crop/photo_crop_view.dart': (1, 'buttons of the crop page'),
  'views/send_preview/send_preview_view.dart': (1, 'button: play, on a video'),
  'views/story_post/story_post_view.dart': (1, 'button: share'),
  'views/story_viewer/story_viewer_view.dart': (1, 'button: another reaction'),
  'views/wallpaper/wall_picker.dart': (2, 'button: my photo; a wallpaper that did not load'),
  'widgets/common/oc_button.dart': (1, 'round buttons'),
  'widgets/common/oc_call_parts.dart': (1, 'buttons of a call'),
  'widgets/common/oc_caption_bar.dart': (1, 'button: send'),
  'widgets/common/oc_checkbox.dart': (1, 'tick'),
  'widgets/common/oc_choice_card.dart': (1, 'tick'),
  'widgets/common/oc_composer.dart': (3, 'buttons: send, record'),
  'widgets/common/oc_fab.dart': (1, 'button: new chat'),
  'widgets/common/oc_gif.dart': (1, 'a GIF that did not load'),
  'widgets/common/oc_media_editor.dart': (3, 'buttons of the editor, its bin'),
  'widgets/common/oc_message_menu.dart': (1, 'button: another reaction'),
  'widgets/common/oc_message_parts.dart': (3, 'a note with its words; a photo on its way; button: play a voice message'),
  'widgets/common/oc_sticker.dart': (1, 'a sticker that did not load'),
};

final _box = RegExp(r'\b(Container|DecoratedBox|AnimatedContainer|ColoredBox|Material|Ink|OcSurface|CircleAvatar)\(');
final _words = RegExp(r'\b(Text|OcListRow|TextField|line)\(');

List<int> _found(String s) => [
      for (final m in _box.allMatches(s))
        if (_whole(s, m) case final b when b.length < 1100 && b.contains(RegExp(r'\bIcon\(')) && b.contains(RegExp(r'(color|kind|gradient):')) && !b.contains(_words) && !_box.hasMatch(b.substring(m.group(0)!.length)))
          '\n'.allMatches(s.substring(0, m.start)).length + 1,
    ];

String _whole(String s, RegExpMatch m) {
  var depth = 0;
  for (var i = m.end - 1; i < s.length; i++) {
    if (s[i] == '(') depth++;
    if (s[i] == ')' && --depth == 0) return s.substring(m.start, i + 1);
  }
  return '';
}

void main() {
  test('no icon sits on a circle or a tile', () {
    final wrong = <String>[];
    for (final f in Directory('lib/ui').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final name = f.path.substring('lib/ui/'.length), lines = _found(f.readAsStringSync()), n = _fine[name]?.$1 ?? 0;
      if (lines.length != n) wrong.add('$name: ${lines.length} (lines ${lines.join(', ')}), $n expected');
    }
    expect(wrong, isEmpty, reason: 'an icon has no background unless it is a button: draw the Icon alone, or list the button in this test');
  });

  test('the reading finds one', () {
    expect(_found("Center(child: Container(decoration: BoxDecoration(color: x), child: Icon(y)))"), [1]);
    expect(_found("Center(child: Icon(y, color: x))"), isEmpty);
  });
}
