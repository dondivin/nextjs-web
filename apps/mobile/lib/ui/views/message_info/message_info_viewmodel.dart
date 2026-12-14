import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// C14 Message info: who received my message and who read it (from the receipts).
class MessageInfoViewModel extends ReactiveViewModel with OcTexts {
  MessageInfoViewModel({required this.roomId, required this.messageId});

  final String roomId;
  final String messageId;
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  ApiMessage? get message => chat.messages(roomId).where((m) => m.id == messageId).firstOrNull;

  /// readers: (person, read at or null, delivered at or null), newest first
  List<({String who, int? read, int? delivered})> get people {
    final m = message;
    if (m == null) return const [];
    final out = <({String who, int? read, int? delivered})>[];
    chat.receiptsOf(roomId).forEach((reader, r) {
      if (reader == chat.uid) return;
      final read = r.read >= m.ts ? r.read : null;
      final delivered = r.delivered >= m.ts ? r.delivered : read;
      if (read != null || delivered != null) out.add((who: reader, read: read, delivered: delivered));
    });
    out.sort((a, b) => (b.read ?? b.delivered ?? 0).compareTo(a.read ?? a.delivered ?? 0));
    return out;
  }

  List<({String who, int? read, int? delivered})> get readers => people.where((x) => x.read != null).toList();
  List<({String who, int? read, int? delivered})> get deliveredOnly => people.where((x) => x.read == null).toList();

  String name(String who) => who == 'team' ? t('chat.agentDefault') : chat.nameOf(who);
  String? gradient(String who) => chat.profiles[who]?.gradient;
  String? photo(String who) {
    final u = chat.profiles[who]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String at(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms), now = DateTime.now();
    final day = OcFormat.day(d, now, today: '', yesterday: t('time.yesterday'));
    return day.isEmpty ? OcFormat.time(d) : '$day ${OcFormat.time(d)}';
  }

  OcTick? get tick => message == null ? null : chat.tickOf(roomId, message!);
}
