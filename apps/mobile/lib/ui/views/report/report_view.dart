import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../../utils/format.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'report_viewmodel.dart';

/// J4 Report a message (a page, not a sheet): the message, why, Send report; then "Thanks, we've got it" with
/// "Also block" and "Hide their messages in this room".
class ReportView extends StackedView<ReportViewModel> {
  const ReportView({super.key, required this.roomId, required this.messageId});

  final String roomId;
  final String messageId;

  @override
  Widget builder(BuildContext context, ReportViewModel m, Widget? child) => m.sent ? _sent(context, m) : _form(context, m);

  Widget _form(BuildContext context, ReportViewModel m) {
    final p = context.oc;
    final msg = m.message;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.reportTitle'),
      gap: OcSpace.m,
      actions: [OcButton(key: const Key('report-send'), label: m.t('app.reportSend'), busy: m.isBusy, expand: true, onTap: msg == null || m.reason == null ? null : m.send)],
      children: [
        OcInset(Text(m.t('app.reportAnon', {'name': m.name}), style: OcType.meta.copyWith(color: p.inkSoft))),
        if (msg != null)
          OcInset(Align(
            alignment: Alignment.centerLeft,
            child: OcBubble(mine: false, author: m.name, authorColor: OcGradient.nameColor(m.chat.profiles[msg.by]?.gradient, m.chat.profiles[msg.by]?.color), text: msg.text.isEmpty ? m.chat.messagePreview(msg) : msg.text, time: OcFormat.timeMs(msg.ts)),
          )),
        for (final r in ReportViewModel.reasons)
          OcInset(OcChoiceCard(title: m.label(r), hint: m.hint(r), selected: m.reason == r, onTap: () => m.pick(r))),
        OcComing(child: m.reason == ApiReportInputReason.other ? OcInset(OcTextField(key: const Key('report-note'), controller: m.note, label: m.t('app.reportNote'), maxLength: 140)) : null),
      ],
    );
  }

  Widget _sent(BuildContext context, ReportViewModel m) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      actions: [OcButton(key: const Key('report-done'), label: m.roomText(m.kind, 'app.backToRoom'), expand: true, onTap: () => Navigator.of(context).maybePop())],
      children: [
        const SizedBox(height: OcSpace.xl),
        const Center(child: OcStatusIcon(icon: Icons.check_rounded)),
        OcInset(Column(children: [
          Semantics(header: true, child: Text(m.t('app.reportThanks'), textAlign: TextAlign.center, style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          Text(m.t('app.reportThanksBody'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft)),
        ])),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          child: Column(children: [
            if (m.canBlock) ...[
              OcSwitchRow(title: m.t('app.alsoBlock', {'name': m.name}), hint: m.t('app.alsoBlockHint'), value: m.blocked, onChanged: m.setBlocked),
              Divider(height: 1, color: p.line),
            ],
            OcSwitchRow(title: m.roomText(m.kind, 'app.hideTheirs'), value: m.hidden, onChanged: m.setHidden),
          ]),
        )),
      ],
    );
  }

  @override
  ReportViewModel viewModelBuilder(BuildContext context) => ReportViewModel(roomId: roomId, messageId: messageId);
}
