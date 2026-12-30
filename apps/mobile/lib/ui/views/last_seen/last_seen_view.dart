import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../constants/oc_brand.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart' hide OcBrand;

/// Settings → Last seen and read receipts (`privacy`): shown at once, waits in the send queue while offline.
class LastSeenViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  Future<void> _guard(Future<void> Function() work) async {
    try {
      await work();
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  Future<void> pick(ApiMeSeen who) async {
    if (who != chat.seenPolicy) await _guard(() => chat.setPrivacy(seen: who));
  }

  Future<void> setReceipts(bool on) => _guard(() => chat.setPrivacy(receipts: on));
}

class LastSeenView extends StackedView<LastSeenViewModel> {
  const LastSeenView({super.key});

  @override
  Widget builder(BuildContext context, LastSeenViewModel m, Widget? child) {
    final p = context.oc;
    Widget choice(ApiMeSeen who, String title, {String? hint}) =>
        OcInset(OcChoiceCard(title: title, hint: hint, selected: m.chat.seenPolicy == who, onTap: () => m.pick(who)));
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.lastSeen'),
      gap: OcSpace.s,
      children: [
        OcInset(Text(m.t('app.lastSeen.who'), style: OcType.body.copyWith(color: p.inkSoft))),
        choice(ApiMeSeen.everyone, m.t('app.lastSeen.everyone')),
        choice(ApiMeSeen.contacts, m.t('app.lastSeen.contacts'), hint: m.t('app.lastSeen.contactsHint')),
        choice(ApiMeSeen.nobody, m.t('app.lastSeen.nobody')),
        OcInset(Text(m.t('app.lastSeen.note', {'name': OcBrand.name}), style: OcType.meta.copyWith(color: p.inkSoft))),
        const SizedBox(height: OcSpace.s),
        OcInset(
          OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcSwitchRow(title: m.t('app.readReceipts'), hint: m.t('app.readReceiptsHint'), value: m.chat.readReceipts, onChanged: m.setReceipts),
          ),
          margin: OcSpace.l,
        ),
      ],
    );
  }

  @override
  LastSeenViewModel viewModelBuilder(BuildContext context) => LastSeenViewModel();
}
