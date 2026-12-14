import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';

/// F3 Who can message me: Anyone · Ask first · People I chat with (no new private chats) → `pm-policy`.
class WhoCanMessageViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  ApiMePmPolicy get policy => chat.pmPolicy;

  Future<void> pick(ApiMePmPolicy p) async {
    if (p == policy) return;
    try {
      await runBusyFuture(chat.setPmPolicy(p), throwException: true);
      locator<ToastService>().show(t('pm.policy.saved'), kind: OcToastKind.ok);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }
}

class WhoCanMessageView extends StackedView<WhoCanMessageViewModel> {
  const WhoCanMessageView({super.key});

  @override
  Widget builder(BuildContext context, WhoCanMessageViewModel m, Widget? child) => OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.whoCanMessage'),
        gap: OcSpace.s,
        children: [
          OcInset(OcChoiceCard(title: m.t('pm.policy.everyone'), hint: m.t('app.pm.anyoneHint'), selected: m.policy == ApiMePmPolicy.everyone, onTap: m.isBusy ? null : () => m.pick(ApiMePmPolicy.everyone))),
          OcInset(OcChoiceCard(title: m.t('pm.policy.request'), hint: m.t('app.pm.requestHint'), selected: m.policy == ApiMePmPolicy.request, onTap: m.isBusy ? null : () => m.pick(ApiMePmPolicy.request))),
          OcInset(OcChoiceCard(title: m.t('app.pm.nobody'), hint: m.t('app.pm.nobodyHint'), selected: m.policy == ApiMePmPolicy.nobody, onTap: m.isBusy ? null : () => m.pick(ApiMePmPolicy.nobody))),
        ],
      );

  @override
  WhoCanMessageViewModel viewModelBuilder(BuildContext context) => WhoCanMessageViewModel();
}
