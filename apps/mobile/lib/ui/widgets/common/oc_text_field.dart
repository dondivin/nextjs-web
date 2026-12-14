import 'package:flutter/material.dart';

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
  final bool autofocus;
  final bool enabled;

  /// texts of the show / hide button (translated by the caller)
  final String showLabel;
  final String hideLabel;

  @override
  State<OcTextField> createState() => _OcTextFieldState();
}

class _OcTextFieldState extends State<OcTextField> {
  late bool _hidden = widget.secret;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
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
      maxLines: widget.secret ? 1 : widget.maxLines,
      minLines: 1,
      autofocus: widget.autofocus,
      autocorrect: !widget.secret,
      enableSuggestions: !widget.secret,
      style: OcType.message.copyWith(fontSize: 17, color: p.ink, height: 1.3),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        border: InputBorder.none,
        hintText: widget.hint,
        hintStyle: OcType.message.copyWith(fontSize: 17, color: p.inkSoft.withValues(alpha: .7)),
        contentPadding: const EdgeInsets.only(top: 2),
      ),
    );
    final toggle = widget.secret
        ? Semantics(
            button: true,
            label: _hidden ? widget.showLabel : widget.hideLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _hidden = !_hidden),
              child: SizedBox(width: 36, height: 32, child: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.inkSoft, size: 20)),
            ),
          )
        : null;
    final ring = bad ? p.bad : (_focus.hasFocus ? p.action : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _focus.requestFocus(),
          child: AnimatedContainer(
            duration: OcMotion.colour,
            decoration: BoxDecoration(
              borderRadius: OcShapes.r(18),
              boxShadow: ring == null ? null : [BoxShadow(color: ring, spreadRadius: 2)],
            ),
            child: OcSurface(
              kind: OcSurfaceKind.card,
              radius: 18,
              padding: EdgeInsets.fromLTRB(16, 10, toggle == null && widget.suffix == null ? 16 : 8, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (widget.label != null) ExcludeSemantics(child: Text(widget.label!, style: OcType.label.copyWith(fontSize: 13, color: p.inkSoft))),
                Row(children: [
                  Expanded(child: Semantics(label: widget.label, child: field)),
                  ?widget.suffix,
                  ?toggle,
                ]),
              ]),
            ),
          ),
        ),
        if (bad)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Semantics(
              liveRegion: true,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.error_outline_rounded, size: 16, color: p.bad)),
                const SizedBox(width: 6),
                Expanded(child: Text(widget.error!, style: OcType.meta.copyWith(color: p.bad))),
              ]),
            ),
          )
        else if (widget.help != null)
          Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: Text(widget.help!, style: OcType.meta.copyWith(color: p.inkSoft))),
      ],
    );
  }
}

/// The search field: a card with a magnifier and a clear button.
class OcSearchField extends StatelessWidget {
  const OcSearchField({super.key, required this.controller, required this.hint, this.onChanged, this.clearLabel = 'Clear', this.autofocus = false});

  final TextEditingController controller;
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
      child: Row(children: [
        Icon(Icons.search_rounded, size: 21, color: p.inkSoft),
        const SizedBox(width: OcSpace.s),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            autofocus: autofocus,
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
      ]),
    );
  }
}
