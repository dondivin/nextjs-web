import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/chat_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// F4 Notifications: message text on the lock screen (`push-prefs {preview}`), muted groups (unmute).
class NotificationSettingsViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  List<({String room, String name})> get muted => [
        for (final r in chat.mutedRooms) (room: r, name: chat.groupOf(r)?.name ?? r),
      ];

  Future<void> _guard(Future<void> Function() work) async {
    try {
      await runBusyFuture(work(), throwException: true);
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    }
  }

  Future<void> setLockText(bool on) => _guard(() => chat.setLockText(on));
  Future<void> unmute(String room) => _guard(() => chat.setMuted(room, false));
}

class NotificationSettingsView extends StackedView<NotificationSettingsViewModel> {
  const NotificationSettingsView({super.key});

  @override
  Widget builder(BuildContext context, NotificationSettingsViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.notifications'),
      children: [
        OcInset(OcNotice(text: m.t('app.pushOnPhone'), kind: OcNoticeKind.info)),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: OcSwitchRow(title: m.t('app.lockText'), hint: m.t('app.lockTextHint'), value: m.chat.lockText, onChanged: m.isBusy ? null : m.setLockText),
        ), margin: OcSpace.l),
        OcSectionTitle(m.t('app.mutedGroups')),
        if (m.muted.isEmpty)
          OcInset(Text(m.t('app.noMuted'), style: OcType.meta.copyWith(color: p.inkSoft)))
        else
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: Column(children: [
              for (var i = 0; i < m.muted.length; i++) ...[
                if (i > 0) Divider(height: 1, color: p.line),
                OcListRow(
                  leading: Icon(Icons.notifications_off_outlined, color: p.inkSoft),
                  title: m.muted[i].name,
                  trailing: OcChip(label: m.t('app.unmute'), onTap: m.isBusy ? null : () => m.unmute(m.muted[i].room)),
                ),
              ],
            ]),
          ), margin: OcSpace.l),
      ],
    );
  }

  @override
  NotificationSettingsViewModel viewModelBuilder(BuildContext context) => NotificationSettingsViewModel();
}
