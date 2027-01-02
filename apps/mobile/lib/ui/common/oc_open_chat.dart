import 'package:flutter/foundation.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../services/live_service.dart';

/// "Message", "Search": from the page of a person or a group to their chat.
abstract final class OcOpenChat {
  /// the chat that must open its search bar (it was behind the page that asked)
  static final search = ValueNotifier<String?>(null);

  /// Open the chat [room] over the one asking (a tap in a message): back returns there.
  static void over(String room) => locator<NavigationService>().navigateToConversationView(roomId: room, preventDuplicates: false).ignore();

  /// Open the chat [room], in place of the page asking. When that chat is already open behind it, go back to it: never the same
  /// chat twice, one on the other. [searching]: with its search bar open.
  static Future<void> go(String room, {bool searching = false}) async {
    final nav = locator<NavigationService>();
    if (locator<LiveService>().room != room) {
      await nav.replaceWithConversationView(roomId: room, searchFor: searching ? '' : null);
      return;
    }
    nav.popUntil((r) => r.isFirst || r.settings.name == Routes.conversationView && (r.settings.arguments as ConversationViewArguments?)?.roomId == room);
    if (searching) {
      search.value = null;
      search.value = room;
    }
  }
}
