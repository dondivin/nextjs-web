import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/chat_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/push_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// F4 Notifications: allow them (only when the phone doesn't), message text on the lock screen (`push-prefs {preview}`), muted groups (unmute).
class NotificationSettingsViewModel extends ReactiveViewModel with OcTexts, WidgetsBindingObserver {
  final chat = locator<ChatService>();

  bool get reachable => locator<PushService>().reachable;

  /// the phone lets TalkBie notify (null: not known yet)
  bool? allowed;

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    await _look();
  }

  Future<void> _look() async {
    if (!reachable) return;
    final now = await locator<PermissionService>().status(OcPermission.notifications) == OcPermissionState.granted;
    if (disposed || now == allowed) return;
    allowed = now;
    rebuildUi();
  }

  /// asks the phone, or shows the way to its Settings when it was refused for good
  Future<void> allow() async {
    await locator<PermissionFlow>().ensure(OcPermission.notifications);
    await _look();
  }

  /// (back from the phone's Settings)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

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
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // (said only when it is so: notifications that work need no words)
          if (!m.reachable) OcInset(Padding(padding: const EdgeInsets.only(bottom: OcSpace.l), child: OcNotice(m.t('app.pushOnPhone')))),
          OcComing(
            child: m.allowed != false
                ? null
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    OcInset(OcSurface(
                      kind: OcSurfaceKind.card,
                      radius: 22,
                      child: OcListRow(key: const Key('notifications-allow'), leading: Icon(Icons.notifications_none_rounded, color: p.action), title: m.t('app.perm.notifications.allow'), onTap: m.allow),
                    )),
                    const SizedBox(height: OcSpace.s),
                    OcInset(OcNotice(m.t('app.perm.notifications.offBody'))),
                    const SizedBox(height: OcSpace.l),
                  ]),
          ),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcSwitchRow(title: m.t('app.lockText'), hint: m.t('app.lockTextHint'), value: m.chat.lockText, onChanged: m.isBusy ? null : m.setLockText),
          )),
        ]),
        OcSectionTitle(m.t('app.mutedRooms')),
        if (m.muted.isEmpty)
          OcInset(Text(m.t('app.noMutedRooms'), style: OcType.meta.copyWith(color: p.inkSoft)))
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
          )),
      ],
    );
  }

  @override
  NotificationSettingsViewModel viewModelBuilder(BuildContext context) => NotificationSettingsViewModel();

  @override
  void onViewModelReady(NotificationSettingsViewModel viewModel) => viewModel.init();
}
