import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/config_service.dart';
import '../../../services/e2ee_service.dart' show OcOncePhoto;
import '../../../services/phone_lock.dart';
import '../../../services/transfer_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_change.dart';
import '../../widgets/common/oc_coming.dart';
import '../../widgets/common/oc_moving.dart';

/// A view-once photo, the only time it is seen. It stays in memory and is gone with this page: on Back, or when the
/// app is left. Android forbids screenshots and recordings meanwhile; an iPhone can't.
class OnceViewerView extends StatefulWidget {
  const OnceViewerView({super.key, required this.message, required this.title, required this.subtitle});

  final ApiMessage message;

  /// who sent it, when
  final String title, subtitle;

  @override
  State<OnceViewerView> createState() => _OnceViewerViewState();
}

class _OnceViewerViewState extends State<OnceViewerView> with WidgetsBindingObserver {
  final _phone = locator<PhoneLockService>();
  OcOncePhoto? _photo;
  OcError? _error;

  /// another app is over this one (the list of recent apps, a call): nothing shows
  bool _covered = false;

  String _t(String key) => locator<ConfigService>().t(key);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_error != null) setState(() => _error = null);
    try {
      // (no screenshot from the first frame on)
      await _phone.secureScreen(true);
      final p = await locator<ChatService>().openOnce(widget.message);
      if (mounted) setState(() => _photo = p);
    } on OcError catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // (left while it was still opening: it waits, or it would be lost unseen)
    if (_photo != null && (state == AppLifecycleState.hidden || state == AppLifecycleState.paused)) {
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
      return;
    }
    setState(() => _covered = state != AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_phone.secureScreen(false));
    if (_photo case final p?) unawaited(MemoryImage(p.bytes).evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _photo, e = _error;
    final white = OcType.body.copyWith(color: Colors.white);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.l, OcSpace.s),
              child: Row(children: [
                IconButton(key: const Key('once-close'), tooltip: _t('md.close'), onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                const SizedBox(width: OcSpace.s),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: white.copyWith(fontWeight: FontWeight.w700)),
                    Text(widget.subtitle, style: OcType.meta.copyWith(color: Colors.white70)),
                  ]),
                ),
                const Icon(Icons.looks_one_outlined, color: Colors.white),
              ]),
            ),
            Expanded(
              child: _covered
                  ? const SizedBox.expand()
                  // (covered at once, above; the rest changes softly)
                  : OcChange.pop(value: p == null, child: SizedBox.expand(child: p != null
                      ? InteractiveViewer(
                          maxScale: 5,
                          child: Center(
                            child: Image.memory(p.bytes, key: const Key('once-photo'), fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
                          ),
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(OcSpace.xl),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              if (e == null) ...[
                                ValueListenableBuilder(valueListenable: locator<TransferService>().of(widget.message.id), builder: (_, now, _) => OcRing(part: now?.part, back: Colors.white12)),
                                const SizedBox(height: OcSpace.m),
                              ],
                              Text(e == null ? _t('e2ee.opening') : e.message ?? _t('once.err.load'), key: const Key('once-text'), textAlign: TextAlign.center, style: white),
                              // (gone for good: nothing to try again)
                              if (e != null && e.status != 410)
                                TextButton(key: const Key('once-retry'), onPressed: _open, child: Text(_t('mp.retry'), style: white.copyWith(fontWeight: FontWeight.w700))),
                            ]),
                          ),
                        ))),
            ),
            if (!_covered)
              OcComing(child: p == null ? null : Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, OcSpace.m),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (p.caption.isNotEmpty) ...[
                    ConstrainedBox(constraints: const BoxConstraints(maxHeight: 120), child: SingleChildScrollView(child: Text(p.caption, textAlign: TextAlign.center, style: OcType.message.copyWith(color: Colors.white)))),
                    const SizedBox(height: OcSpace.s),
                  ],
                  Text(_t('once.hint'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: Colors.white70)),
                ]),
              )),
          ]),
        ),
      ),
    );
  }
}
