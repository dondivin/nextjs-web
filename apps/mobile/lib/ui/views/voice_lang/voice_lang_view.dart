import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/voice_text.dart';
import '../../../services/voice_text_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/widgets.dart';

class VoiceLangViewModel extends ReactiveViewModel with OcTexts {
  final _voice = locator<VoiceTextService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_voice];

  List<OcVoiceLang> get langs => _voice.langs;
  bool isLast(OcVoiceLang l) => _voice.lang?.tag == l.tag;

  Future<void> pick(OcVoiceLang l) async {
    await _voice.setLang(l);
    locator<NavigationService>().back(result: l);
  }
}

/// The language spoken in a voice message, before the phone writes it down. Gives back the one picked (kept for the next).
class VoiceLangView extends StackedView<VoiceLangViewModel> {
  const VoiceLangView({super.key});

  @override
  Widget builder(BuildContext context, VoiceLangViewModel m, Widget? child) => OcLangPage(
        title: m.t('voiceText.lang'),
        backLabel: m.t('app.back'),
        about: m.t('voiceText.private'),
        rows: [for (final l in m.langs) (key: Key('voice-lang-${l.tag}'), name: l.name, detail: l.ready ? null : m.t('voiceText.once'), on: m.isLast(l), onTap: () => m.pick(l))],
      );

  @override
  VoiceLangViewModel viewModelBuilder(BuildContext context) => VoiceLangViewModel();
}
