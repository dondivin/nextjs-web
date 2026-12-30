import 'dart:async';

import 'generated/api_client.g.dart';

/// Follows one file on its way to the server or from it: how much of it has gone ([onBytes]), and a way to [stop] it.
class OcWatch {
  OcWatch({this.onBytes});

  /// [done] of [total] bytes; [total] 0: not known
  final void Function(int done, int total)? onBytes;

  final _stop = Completer<void>();
  bool get isStopped => _stop.isCompleted;
  Future<void> get stopped => _stop.future;
  void stop() {
    if (!_stop.isCompleted) _stop.complete();
  }
}

/// a file that was stopped on its way (it is not a failure)
class OcStopped implements Exception {
  const OcStopped();
}

/// a file to send, followed on its way
class OcWatchedUpload extends OcUpload {
  OcWatchedUpload(OcUpload file, this.watch) : super(bytes: file.bytes, filename: file.filename, contentType: file.contentType);
  final OcWatch watch;
}
