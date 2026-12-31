import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/translation.dart';
import '../../../services/chat_service.dart';
import '../../../services/translate_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/widgets.dart';

class TranslateLangViewModel extends ReactiveViewModel with OcTexts {
  TranslateLangViewModel(this.room);
  final String room;
  final _translate = locator<TranslateService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_translate];

  void ready() => _translate.ready().ignore();
  List<OcTrLang> get langs => _translate.langs(room);
  bool isLast(OcTrLang l) => _translate.into(room)?.code == l.code;
  String get about => t(_translate.asksGoogle(room) ? 'tr.open' : _translate.isOpen(room) ? 'tr.alone' : 'tr.private');

  bool get auto => _translate.auto(room);
  void setAuto(bool on) => _translate.setAuto(room, on);

  Future<void> pick(OcTrLang l) async {
    await _translate.setInto(l);
    locator<NavigationService>().back(result: l);
  }
}

/// J9: how the messages of the chat [room] are translated: by themselves or when asked, and into which language. Gives back the one
/// picked (kept for the next).
class TranslateLangView extends StackedView<TranslateLangViewModel> {
  const TranslateLangView({super.key, required this.room});
  final String room;

  @override
  Widget builder(BuildContext context, TranslateLangViewModel m, Widget? child) => OcLangPage(
        title: m.t('tr.to'),
        backLabel: m.t('app.back'),
        of: locator<ChatService>().titleOf(room),
        about: m.about,
        top: OcSwitchRow(key: const Key('tr-auto'), title: m.t('tr.auto'), hint: m.t('tr.autoHint'), value: m.auto, onChanged: m.setAuto),
        rows: [for (final l in m.langs) (key: Key('tr-lang-${l.code}'), name: l.name, detail: l.ready ? null : m.t('voiceText.once'), on: m.isLast(l), onTap: () => m.pick(l))],
      );

  @override
  void onViewModelReady(TranslateLangViewModel viewModel) => viewModel.ready();

  @override
  TranslateLangViewModel viewModelBuilder(BuildContext context) => TranslateLangViewModel(room);
}
