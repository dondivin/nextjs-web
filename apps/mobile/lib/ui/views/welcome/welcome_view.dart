import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'welcome_viewmodel.dart';

/// A3 Welcome.
class WelcomeView extends StackedView<WelcomeViewModel> {
  const WelcomeView({super.key});

  @override
  Widget builder(BuildContext context, WelcomeViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      header: false,
      top: 0,
      gap: 0,
      actions: [
        OcButton(label: m.t('auth.submitSignUp'), onTap: m.signUp, expand: true),
        OcButton(label: m.t('app.haveAccount'), kind: OcButtonKind.plain, onTap: m.signIn, expand: true),
        Center(child: OcTextLink(label: m.t('auth.asGuest'), onTap: m.asGuest, muted: true)),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.l, 0),
          child: Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: OcLogo(size: 30, bubble: p.action, marks: p.onAction, word: m.siteName, wordColor: p.ink, wordSize: 24, label: m.siteName))),
            const SizedBox(width: OcSpace.s),
            if (m.manyLanguages)
              OcPressable(
                onTap: m.isBusy ? null : m.pickLanguage,
                label: '${m.t('app.language')}: ${m.language}',
                child: OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.language_rounded, size: 17, color: p.ink),
                    const SizedBox(width: 6),
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: Text(m.language, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 14, color: p.ink))),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: OcSpace.xl),
        const _Art(),
        const SizedBox(height: OcSpace.xxl),
        OcInset(OcRichText(m.raw('app.welcomeTitle'), style: OcType.title.copyWith(fontSize: 30, height: 1.12, color: p.ink), emColor: p.action)),
        const SizedBox(height: OcSpace.m),
        OcInset(Text(m.t('app.welcomeIntro'), style: OcType.message.copyWith(fontSize: 15.5, height: 1.5, color: p.inkSoft))),
      ],
    );
  }

  @override
  WelcomeViewModel viewModelBuilder(BuildContext context) => WelcomeViewModel();
}

/// The picture of A3: a phone showing a live match between two tilted cards (drawn, no image files).
class _Art extends StatelessWidget {
  const _Art();

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget side(double turn, Alignment at) => Align(
          alignment: at,
          child: Transform.rotate(
            angle: turn,
            child: Container(
              width: 120,
              height: 210,
              decoration: BoxDecoration(
                borderRadius: OcShapes.r(18),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.action, Color.lerp(p.action, Colors.black, .35)!]),
              ),
              child: Align(alignment: Alignment.centerLeft, child: Container(margin: const EdgeInsets.only(left: 14), width: 10, color: p.onAction.withValues(alpha: .25))),
            ),
          ),
        );
    return ExcludeSemantics(
      child: SizedBox(
        height: 260,
        child: Stack(children: [
          side(-.16, const Alignment(-.82, .1)),
          side(.16, const Alignment(.82, .1)),
          Center(
            child: Container(
              width: 148,
              height: 250,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: p.card, borderRadius: OcShapes.r(26), boxShadow: const [BoxShadow(offset: Offset(0, 18), blurRadius: 40, color: Color(0x33000000))]),
              child: ClipRRect(
                borderRadius: OcShapes.r(21),
                child: Stack(fit: StackFit.expand, children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2235), Color(0xFF2E6B3A), Color(0xFF3A8A47)], stops: [0, .45, 1])),
                  ),
                  CustomPaint(painter: _Pitch()),
                  Align(
                    alignment: const Alignment(0, -.55),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: OcShapes.r(12)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('2–1', style: OcType.score(26).copyWith(color: Colors.white)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(color: p.bad, borderRadius: OcShapes.r(6)),
                          child: Text("67'", style: OcType.label.copyWith(fontSize: 10, color: Colors.white)),
                        ),
                      ]),
                    )),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Pitch extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x4DFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final top = size.height * .48;
    canvas.drawLine(Offset(size.width * .3, top), Offset(size.width * .05, size.height), line);
    canvas.drawLine(Offset(size.width * .7, top), Offset(size.width * .95, size.height), line);
    canvas.drawLine(Offset(size.width * .3, top), Offset(size.width * .7, top), line);
    canvas.drawOval(Rect.fromCenter(center: Offset(size.width / 2, size.height * .72), width: size.width * .36, height: size.height * .12), line);
  }

  @override
  bool shouldRepaint(_Pitch old) => false;
}
