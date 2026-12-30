import 'package:flutter/foundation.dart';

import 'api/oc_watch.dart';

/// Where a file is on its way.
enum OcStep {
  /// being made ready on the phone (a video made smaller, a file encrypted)
  preparing,

  /// its bytes are going, or coming
  moving,

  /// all of it is there: the server's answer is awaited, or the phone opens it (too late to stop)
  finishing,
}

class OcTransfer {
  const OcTransfer(this.step, {this.done = 0, this.total = 0, this.canStop = true});
  final OcStep step;

  /// bytes; [preparing]: hundredths
  final int done, total;
  final bool canStop;

  /// 0–1; null: not known
  double? get part => total <= 0 || step == OcStep.finishing ? null : (done / total).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) => other is OcTransfer && other.step == step && other.done == done && other.total == total && other.canStop == canStop;
  @override
  int get hashCode => Object.hash(step, done, total, canStop);
}

/// The files on their way now, each under a key: a message being sent under its `clientId`, one being brought to the phone
/// under its message's id. The bubbles follow the one they show ([of]) and nothing else is redrawn; services report to it.
class TransferService {
  final _all = <String, ValueNotifier<OcTransfer?>>{};
  final _watches = <String, OcWatch>{};

  ValueListenable<OcTransfer?> of(String key) => _of(key);
  ValueNotifier<OcTransfer?> _of(String key) => _all[key] ??= ValueNotifier(null);

  /// A file starts: give the [OcWatch] to the call that carries it, and [end] it whatever happens.
  OcWatch begin(String key, {OcStep step = OcStep.preparing}) {
    final shown = _of(key);
    late final OcWatch watch;
    watch = OcWatch(onBytes: (done, total) {
      if (_watches[key] != watch || watch.isStopped) return;
      if (total > 0 && done >= total) {
        shown.value = OcTransfer(OcStep.finishing, done: total, total: total, canStop: false);
        return;
      }
      // (a hundredth at a time: the ring glides between them)
      final now = shown.value;
      if (now != null && now.step == OcStep.moving && now.total == total && total > 0 && (done - now.done).abs() < total / 100) return;
      shown.value = OcTransfer(OcStep.moving, done: done, total: total);
    });
    _watches[key] = watch;
    shown.value = OcTransfer(step);
    return watch;
  }

  /// how far the phone is with making it ready (0–1; null: not known)
  void prepare(String key, double? part) {
    if (_watches[key]?.isStopped ?? true) return;
    _of(key).value = OcTransfer(OcStep.preparing, done: ((part ?? 0) * 100).round(), total: part == null ? 0 : 100);
  }

  /// it is there, refused or stopped ([watch]: only if it is still that one)
  void end(String key, [OcWatch? watch]) {
    if (watch != null && _watches[key] != watch) return;
    _watches.remove(key);
    _all[key]?.value = null;
  }

  bool isStopped(String key) => _watches[key]?.isStopped ?? false;

  void stop(String key) => _watches[key]?.stop();

  /// signed out: nothing goes on
  void reset() {
    for (final w in _watches.values.toList()) {
      w.stop();
    }
    _watches.clear();
    for (final n in _all.values) {
      n.value = null;
    }
  }
}
