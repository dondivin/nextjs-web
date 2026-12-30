import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../constants/oc_brand.dart' as brand;
import '../../../services/app_lock_service.dart';
import '../../../services/call_service.dart';
import '../../../services/group_call_service.dart';
import '../../../services/session_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

class _GateModel extends ReactiveViewModel {
  final lock = locator<AppLockService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [lock, locator<CallService>(), locator<GroupCallService>(), locator<SessionService>()];
}

/// Lies over every screen of the app (`MaterialApp.builder`): the lock page while it's locked, a plain page for the
/// app switcher. The screens under it stay as they were, and can't be reached by touch, keyboard or screen reader.
class OcLockGate extends StatelessWidget {
  const OcLockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ViewModelBuilder<_GateModel>.reactive(
        viewModelBuilder: _GateModel.new,
        builder: (context, m, _) {
          final locked = m.lock.visible, covered = m.lock.covered, shut = locked || covered;
          return Stack(fit: StackFit.expand, children: [
            ExcludeFocus(excluding: shut, child: ExcludeSemantics(excluding: shut, child: child)),
            // (it covers at once: nothing of the chats may show; only opening is soft)
            AnimatedSwitcher(
              duration: Duration.zero,
              reverseDuration: context.motion(OcMotion.pop),
              layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [for (final b in before) IgnorePointer(child: ExcludeSemantics(child: b)), ?now]),
              child: locked ? const LockedView() : const SizedBox.shrink(key: ValueKey('open')),
            ),
            if (covered) const _Plain(),
          ]);
        },
      );
}

class _Plain extends StatelessWidget {
  const _Plain();

  @override
  Widget build(BuildContext context) => Scaffold(body: OcBackground(child: Center(child: OcLogo(size: 84, bubble: context.oc.action))));
}

class LockedViewModel extends BaseViewModel with OcTexts {
  final _lock = locator<AppLockService>();

  void ready() => WidgetsBinding.instance.addPostFrameCallback((_) => _lock.unlockAlone());
  Future<void> unlock() => _lock.unlock();
}

/// "TalkBie is locked": the phone asks by itself once; the button asks again.
class LockedView extends StackedView<LockedViewModel> {
  const LockedView({super.key});

  @override
  Widget builder(BuildContext context, LockedViewModel m, Widget? child) {
    final p = context.oc;
    return Scaffold(
      body: OcBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(OcSpace.xl),
            child: Column(children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      OcArrive(child: OcLogo(size: 84, bubble: p.action, label: brand.OcBrand.name)),
                      const SizedBox(height: OcSpace.xl),
                      OcArrive(index: 1, child: Text(m.t('app.lock.locked', {'name': brand.OcBrand.name}), textAlign: TextAlign.center, style: OcType.title.copyWith(color: p.ink))),
                      const SizedBox(height: OcSpace.s),
                      OcArrive(index: 2, child: Text(m.t('app.lock.how'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft))),
                    ]),
                  ),
                ),
              ),
              OcArrive(index: 3, child: OcButton(key: const Key('app-unlock'), label: m.t('app.lock.unlock'), expand: true, onTap: m.unlock)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  LockedViewModel viewModelBuilder(BuildContext context) => LockedViewModel();

  @override
  void onViewModelReady(LockedViewModel viewModel) => viewModel.ready();
}
