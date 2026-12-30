import 'package:flutter/widgets.dart';

/// Changes in a text box that don't come from the keyboard (the emoji tray): where the cursor is, or in place of what is
/// selected; at the end when the box was never touched.
abstract final class OcTextEdit {
  static TextRange _at(TextEditingValue v) => v.selection.isValid && v.selection.end <= v.text.length ? v.selection : TextRange.collapsed(v.text.length);

  static void insert(TextEditingController c, String s) {
    final v = c.value, at = _at(v);
    c.value = TextEditingValue(text: at.textBefore(v.text) + s + at.textAfter(v.text), selection: TextSelection.collapsed(offset: at.start + s.length));
  }

  /// what the keyboard's delete key does: a whole emoji goes at once
  static void deleteBack(TextEditingController c) {
    final v = c.value, at = _at(v), before = at.textBefore(v.text);
    final left = at.isCollapsed ? before.characters.skipLast(1).toString() : before;
    c.value = TextEditingValue(text: left + at.textAfter(v.text), selection: TextSelection.collapsed(offset: left.length));
  }
}
