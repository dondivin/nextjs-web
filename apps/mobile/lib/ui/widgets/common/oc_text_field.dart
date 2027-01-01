import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/oc_wrong.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// A text field as in the design (A4, A5): a card (radius 18) with its label inside, above the text (13 / 600), the
/// text at 17. Under it: [help] in soft ink, or [error] in red with an icon (then a 2 px red ring).
/// [error] is an already translated text (the validators give keys: translate them with ConfigService.t).
class OcTextField extends StatefulWidget {
  const OcTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.help,
    this.error,
    this.secret = false,
    this.keyboard,
    this.action,
    this.onChanged,
    this.onSubmitted,
    this.autofill,
    this.maxLength,
    this.maxLines = 1,
    this.suffix,
    this.prefix,
    this.autofocus = false,
    this.enabled = true,
    this.showLabel = 'Show',
    this.hideLabel = 'Hide',
  });

  final TextEditingController? controller;
  final String? label;

  /// grey text inside the empty field
  final String? hint;

  /// a line under the field ("At least 8 characters")
  final String? help;
  final String? error;

  /// a password: hidden, with a show / hide button
  final bool secret;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofill;
  final int? maxLength;
  final int? maxLines;
  final Widget? suffix;

  /// a fixed text before what is typed (the @ of a username)
  final String? prefix;
  final bool autofocus;
  final bool enabled;

  /// texts of the show / hide button (translated by the caller)
  final String showLabel;
  final String hideLabel;

  @override
  State<OcTextField> createState() => _OcTextFieldState();
}

class _OcTextFieldState extends State<OcTextField> with SingleTickerProviderStateMixin, OcWrongPart {
  late bool _hidden = widget.secret;
  final _focus = FocusNode();

  /// a short side-to-side shake when an error shows up (not when the phone asks to reduce motion)
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(OcTextField old) {
    super.didUpdateWidget(old);
    if (widget.error != null && widget.error != old.error && !context.reduceMotion) _shake.forward(from: 0);
  }

  @override
  bool get wrong => widget.error != null;

  // (also when the same error is still there after another try)
  @override
  void pointOut() {
    if (!context.reduceMotion) _shake.forward(from: 0);
    if (widget.enabled) _focus.requestFocus();
  }

  @override
  void dispose() {
    _shake.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final bad = widget.error != null;
    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      enabled: widget.enabled,
      obscureText: _hidden,
      keyboardType: widget.keyboard,
      textInputAction: widget.action,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      autofillHints: widget.autofill,
      maxLength: widget.maxLength,
      // (a number field takes digits only, also from a paste such as "123 456")
      inputFormatters: widget.keyboard == TextInputType.number ? [FilteringTextInputFormatter.digitsOnly] : null,
      maxLines: widget.secret ? 1 : widget.maxLines,
      minLines: 1,
      autofocus: widget.autofocus,
      autocorrect: !widget.secret,
      enableSuggestions: !widget.secret,
      style: OcType.message.copyWith(color: p.ink, height: 1.3),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        border: InputBorder.none,
        hintText: widget.hint,
        hintStyle: OcType.message.copyWith(color: p.inkSoft.withValues(alpha: .7)),
        contentPadding: const EdgeInsets.symmetric(vertical: 3),
      ),
    );
    final toggle = widget.secret
        ? Semantics(
            button: true,
            label: _hidden ? widget.showLabel : widget.hideLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _hidden = !_hidden),
              child: SizedBox(width: 44, height: 44, child: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.inkSoft, size: 20)),
            ),
          )
        : null;
    final ring = bad ? p.bad : (_focus.hasFocus ? p.action : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(offset: Offset(math.sin(_shake.value * math.pi * 4) * (1 - _shake.value) * 9, 0), child: child),
          child: GestureDetector(
            onTap: () => _focus.requestFocus(),
            child: AnimatedContainer(
              duration: OcMotion.colour,
              // (around it and over its shadow, not under it: glass would show it)
              foregroundDecoration: BoxDecoration(
                borderRadius: OcShapes.r(18),
                border: Border.all(color: ring ?? p.action.withValues(alpha: 0), width: 2, strokeAlign: BorderSide.strokeAlignOutside),
              ),
              child: OcSurface(
                kind: OcSurfaceKind.card,
                radius: 18,
                padding: EdgeInsets.fromLTRB(16, 12, toggle == null && widget.suffix == null ? 16 : 8, 12),
                // (the button stands beside both lines: the field is as high as one without)
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.label != null)
                            ExcludeSemantics(
                              child: Text(widget.label!, style: OcType.label.copyWith(color: p.inkSoft)),
                            ),
                          Row(
                            children: [
                              if (widget.prefix != null) ExcludeSemantics(child: Text(widget.prefix!, style: OcType.message.copyWith(color: p.inkSoft, height: 1.3))),
                              Expanded(
                                child: Semantics(label: widget.label, child: field),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    ?widget.suffix,
                    ?toggle,
                  ],
                ),
              ),
            ),
          ),
        ),
        // (the error grows open under the field and fades in; the help line gives way to it)
        _Grow(
          still: context.reduceMotion,
          child: AnimatedSwitcher(
            duration: context.reduceMotion ? Duration.zero : OcMotion.colour,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -.3), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: bad
                ? Padding(
                    key: ValueKey(widget.error),
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                    child: Semantics(
                      liveRegion: true,
                      child: SizedBox(width: double.infinity, child: Text(widget.error!, style: OcType.meta.copyWith(color: p.bad))),
                    ),
                  )
                : widget.help != null
                ? Padding(
                    key: const ValueKey('help'),
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                    // (as wide as the field: a short line stays on the left too)
                    child: SizedBox(width: double.infinity, child: Text(widget.help!, style: OcType.meta.copyWith(color: p.inkSoft))),
                  )
                : const SizedBox(key: ValueKey('none'), width: double.infinity),
          ),
        ),
      ],
    );
  }
}

/// The search field: a card with a magnifier and a clear button.
class OcSearchField extends StatelessWidget {
  const OcSearchField({super.key, required this.controller, required this.hint, this.onChanged, this.clearLabel = 'Clear', this.autofocus = false, this.focusNode});

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String>? onChanged;
  final String clearLabel;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: OcShapes.tap / 2 + 2,
      padding: const EdgeInsets.only(left: 14, right: 4),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 21, color: p.inkSoft),
          const SizedBox(width: OcSpace.s),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              autofocus: autofocus,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              style: OcType.body.copyWith(color: p.ink),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: OcType.body.copyWith(color: p.inkSoft),
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => controller.text.isEmpty
                ? const SizedBox(width: 40)
                : IconButton(
                    tooltip: clearLabel,
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                    },
                    icon: Icon(Icons.close_rounded, size: 20, color: p.inkSoft),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Grows open (and closed) as what is under a field changes; no growing when the phone asks to reduce motion (an
/// AnimatedSize with no duration is not allowed).
class _Grow extends StatelessWidget {
  const _Grow({required this.still, required this.child});

  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => still ? child : AnimatedSize(duration: OcMotion.colour, curve: OcMotion.curve, alignment: Alignment.topCenter, child: child);
}
