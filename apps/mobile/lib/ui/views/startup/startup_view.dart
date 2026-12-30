import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'startup_viewmodel.dart';

/// A1 Splash and connecting: the action colour glowing, the mark, the name, a thin bar.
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
          child: Stack(children: [
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                OcLogo(size: 112, bubble: p.onAction, marks: p.action, label: model.siteName),
                const SizedBox(height: 18),
                ExcludeSemantics(child: Text(model.siteName, style: OcType.score(52).copyWith(color: p.onAction, height: .9))),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 56,
              child: Column(children: [
                OcProgressBar(color: p.onAction, track: p.onAction.withValues(alpha: .25), label: model.connecting ?? model.siteName),
                if (model.connecting != null) ...[
                  const SizedBox(height: 12),
                  OcArrive(child: ExcludeSemantics(child: Text(model.connecting!, style: OcType.meta.copyWith(color: p.onAction.withValues(alpha: .85))))),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  StartupViewModel viewModelBuilder(BuildContext context) => StartupViewModel();

  @override
  void onViewModelReady(StartupViewModel viewModel) => viewModel.start();
}
