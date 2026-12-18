import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// Find channels / Find groups: the public ones I'm not in (the server already sends every group I may see, so this
/// is the phone's own list: no waiting), biggest first, found by typing. A tap opens its info, where I join.
class FindGroupsViewModel extends ReactiveViewModel with OcTexts {
  FindGroupsViewModel({required this.channels});

  final bool channels;
  final chat = locator<ChatService>();
  final query = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  List<ApiGroup> get _all => [
        for (final g in chat.groups)
          if ((g.kind == ApiGroupKind.channel) == channels && !OcJoined.of(g)) g,
      ]..sort((a, b) => b.members.compareTo(a.members));

  bool get hasAny => _all.isNotEmpty;

  /// the ones whose name or description has every typed word
  List<ApiGroup> get found {
    final words = query.text.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [for (final g in _all) if (words.every('${g.name} ${g.description}'.toLowerCase().contains)) g];
  }

  void changed(String _) => rebuildUi();

  String title() => t(channels ? 'groups.findChannels' : 'groups.findGroups');

  String line(ApiGroup g) {
    final kind = t('groups.kind.${g.kind.wire}');
    final size = g.members == 1 ? t('groups.sub1', {'kind': kind}) : t('groups.sub', {'kind': kind, 'n': OcFormat.count(g.members)});
    return g.description.trim().isEmpty ? size : '$size · ${g.description.trim()}';
  }

  String? photo(ApiGroup g) => g.photo == null || g.photo!.isEmpty ? null : locator<ApiService>().fileUrl(g.photo!);

  void open(ApiGroup g) => locator<NavigationService>().navigateToGroupInfoView(groupId: g.id);

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }
}
