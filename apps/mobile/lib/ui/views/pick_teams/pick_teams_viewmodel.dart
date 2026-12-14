import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/match_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J1 Who do you follow: the teams known from the matches, a search, tap to pick; their matches go to the top.
class PickTeamsViewModel extends BaseViewModel with OcTexts {
  final _chat = locator<ChatService>();
  final search = TextEditingController();

  List<ApiTeam> _all = const [];
  late final picked = <String>{..._chat.myTeams};
  bool failed = false;

  Future<void> load() async {
    await runBusyFuture(() async {
      try {
        _all = await locator<MatchService>().teams();
      } on OcError {
        failed = true;
      }
    }());
  }

  /// my teams first, then the search
  List<ApiTeam> get teams {
    final q = search.text.trim().toLowerCase();
    final list = q.isEmpty ? _all : _all.where((t) => t.name.toLowerCase().contains(q)).toList();
    return [...list.where((t) => picked.contains(t.name)), ...list.where((t) => !picked.contains(t.name))];
  }

  void toggle(String name) {
    picked.contains(name) ? picked.remove(name) : picked.add(name);
    rebuildUi();
  }

  String get saveLabel => picked.isEmpty ? t('app.followNone') : t(picked.length == 1 ? 'app.followN1' : 'app.followN', {'n': picked.length});

  Future<void> save() async {
    try {
      await runBusyFuture(_chat.setMyTeams(picked.toList()), throwException: true);
      locator<NavigationService>().back();
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}
