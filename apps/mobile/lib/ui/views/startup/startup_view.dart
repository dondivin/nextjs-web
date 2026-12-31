import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'startup_viewmodel.dart';

/// A1 Splash: the action colour glowing, the mark, the name. No bar and no "connecting" line (owner, 2026-12-31).
class StartupView extends StackedView<StartupViewModel> {
  const StartupView({super.key});

  @override
  Widget builder(BuildContext context, StartupViewModel model, Widget? child) {
    final p = context.oc;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(0, -.2), radius: 1.1, colors: [p.action, p.action, const Color(0xFF140409)], stops: const [0, .32, 1]),
        ),
        child: SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              OcLogo(size: 112, bubble: p.onAction, marks: p.action, label: model.siteName),
              const SizedBox(height: 18),
              ExcludeSemantics(child: Text(model.siteName, style: OcType.score(52).copyWith(color: p.onAction, height: .9))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  StartupViewModel viewModelBuilder(BuildContext context) => StartupViewModel();

  @override
  void onViewModelReady(StartupViewModel viewModel) => viewModel.start();
}
