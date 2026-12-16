import 'package:flutter/widgets.dart';

import '../../../services/api/generated/api_models.g.dart';

/// One line of a conversation, in display order (oldest first).
sealed class OcItem {
  const OcItem();
}

/// "Today", "12 Dec"
final class OcDayItem extends OcItem {
  const OcDayItem(this.text);
  final String text;
}

/// "New messages"
final class OcNewItem extends OcItem {
  const OcNewItem();
}

/// "This is the start of the conversation" / loading older
final class OcStartItem extends OcItem {
  const OcStartItem({required this.loading});
  final bool loading;
}

/// An inline system note (e.g. end-to-end encryption banner, security code changed).
final class OcNoteItem extends OcItem {
  const OcNoteItem(this.text, {this.icon});
  final String text;
  final IconData? icon;
}

/// a goal, a card (C11)
final class OcEventItem extends OcItem {
  const OcEventItem(this.m);
  final ApiMessage m;
}

/// a message; [first] / [last] of a run by the same person (name on the first, tail on the last)
final class OcMessageItem extends OcItem {
  const OcMessageItem(this.m, {required this.first, required this.last});
  final ApiMessage m;
  final bool first;
  final bool last;
}
