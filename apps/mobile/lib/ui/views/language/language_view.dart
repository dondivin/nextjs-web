import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/config_service.dart';
import '../../../services/live_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// F9 Language: every language enabled in the back office; the texts, errors and the stream follow.
class LanguageViewModel extends ReactiveViewModel with OcTexts {
  final _config = locator<ConfigService>();
  final search = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [_config];

  String get current => _config.locale;

  List<ApiLanguage> get languages {
    final q = search.text.trim().toLowerCase();
    return (_config.config?.languages ?? const <ApiLanguage>[])
        .where((l) => q.isEmpty || l.name.toLowerCase().contains(q) || l.nativeName.toLowerCase().contains(q) || l.code.toLowerCase() == q)
        .toList();
  }

  String? icon(ApiLanguage l) => l.iconUrl == null || l.iconUrl!.isEmpty ? null : locator<ApiService>().fileUrl(l.iconUrl!);

  String? busyWith;

  Future<void> pick(ApiLanguage l) async {
    if (l.code == current) return;
    busyWith = l.code;
    rebuildUi();
    try {
      await _config.load(locale: l.code);
      locator<LiveService>().restart();   // the stream's texts in the new language
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'));
    } finally {
      busyWith = null;
      rebuildUi();
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}

class LanguageView extends StackedView<LanguageViewModel> {
  const LanguageView({super.key});

  @override
  Widget builder(BuildContext context, LanguageViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.languages;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.language'),
      children: [
        OcInset(OcSearchField(controller: m.search, hint: m.t('app.searchLanguages'), onChanged: (_) => m.rebuildUi(), clearLabel: m.t('app.search.clear'))),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: Column(children: [
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 56, color: p.line),
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: list[i].code == m.current,
                child: OcListRow(
                  leading: m.icon(list[i]) == null
                      ? Container(width: 28, height: 20, alignment: Alignment.center, decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(4)), child: Text(list[i].code.toUpperCase(), style: OcType.label.copyWith(fontSize: 10, color: p.inkSoft)))
                      : ClipRRect(borderRadius: OcShapes.r(4), child: Image.network(m.icon(list[i])!, width: 28, height: 20, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 28))),
                  title: list[i].nativeName,
                  subtitle: list[i].name,
                  trailing: m.busyWith == list[i].code
                      ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(list[i].code == m.current ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: list[i].code == m.current ? p.action : p.inkSoft),
                  onTap: () => m.pick(list[i]),
                ),
              ),
            ],
          ]),
        ), margin: OcSpace.l),
      ],
    );
  }

  @override
  LanguageViewModel viewModelBuilder(BuildContext context) => LanguageViewModel();
}
