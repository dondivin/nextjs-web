import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/translation.dart';
import '../../../services/translate_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/widgets.dart';

class TranslateLangViewModel extends ReactiveViewModel with OcTexts {
  TranslateLangViewModel(this.room);
  final String room;
  final _translate = locator<TranslateService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_translate];

  List<OcTrLang> get langs => _translate.langs(room);
  bool isLast(OcTrLang l) => _translate.into(room)?.code == l.code;
  String get about => t(_translate.asksGoogle(room) ? 'tr.open' : _translate.isOpen(room) ? 'tr.alone' : 'tr.private');

  Future<void> pick(OcTrLang l) async {
    await _translate.setInto(l);
    locator<NavigationService>().back(result: l);
  }
}

/// J9: the language messages are translated into, in the chat [room]. Gives back the one picked (kept for the next).
class TranslateLangView extends StackedView<TranslateLangViewModel> {
  const TranslateLangView({super.key, required this.room});
  final String room;

  @override
  Widget builder(BuildContext context, TranslateLangViewModel m, Widget? child) => OcLangPage(
        title: m.t('tr.to'),
        backLabel: m.t('app.back'),
        about: m.about,
        rows: [for (final l in m.langs) (key: Key('tr-lang-${l.code}'), name: l.name, detail: l.ready ? null : m.t('voiceText.once'), on: m.isLast(l), onTap: () => m.pick(l))],
      );

  @override
  TranslateLangViewModel viewModelBuilder(BuildContext context) => TranslateLangViewModel(room);
}
