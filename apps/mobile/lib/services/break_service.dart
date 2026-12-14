import 'dart:async';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import 'live_service.dart';
import 'storage_service.dart';

/// How long a break lasts (I7).
enum OcBreakLength { hour, tonight, day, week, month }

/// I7 Take a break, on this phone: while it lasts the live stream stays closed, so nobody sees me online and new
/// messages wait on the server (unread counts come back with the next `hello`); chats show as paused and odds are
/// hidden. It ends by itself at the chosen time, also across restarts.
class BreakService with ListenableServiceMixin {
  BreakService() {
    listenToReactiveValues([_until]);
    final kept = DateTime.tryParse(_storage.read(OcStorageKeys.breakUntil) ?? '');
    if (kept != null && kept.isAfter(now())) {
      _until.value = kept;
      _arm();
    } else if (kept != null) {
      _storage.write(OcStorageKeys.breakUntil, null);
    }
  }

  final _storage = locator<StorageService>();
  final _until = ReactiveValue<DateTime?>(null);
  Timer? _timer;

  /// the clock (tests set their own)
  static DateTime Function() now = DateTime.now;

  /// the morning hour "Tonight" lasts until
  static const morning = 8;

  /// the end of the break (local time), null = no break
  DateTime? get until => _until.value;
  bool get on => _until.value != null;

  /// when a break of this length started now would end
  static DateTime end(OcBreakLength length, [DateTime? from]) {
    final t = from ?? now();
    return switch (length) {
      OcBreakLength.hour => t.add(const Duration(hours: 1)),
      OcBreakLength.tonight => t.hour < morning ? DateTime(t.year, t.month, t.day, morning) : DateTime(t.year, t.month, t.day + 1, morning),
      OcBreakLength.day => t.add(const Duration(days: 1)),
      OcBreakLength.week => t.add(const Duration(days: 7)),
      OcBreakLength.month => t.add(const Duration(days: 30)),
    };
  }

  Future<void> start(OcBreakLength length) async {
    _until.value = end(length);
    await _storage.write(OcStorageKeys.breakUntil, _until.value!.toIso8601String());
    locator<LiveService>().stop();
    _arm();
  }

  /// end it now: the stream again (messages that waited come with `hello`)
  Future<void> stop() async {
    await clear();
    locator<LiveService>().start();
  }

  /// forget the break without reconnecting (signing out does its own reconnect)
  Future<void> clear() async {
    _timer?.cancel();
    _until.value = null;
    await _storage.write(OcStorageKeys.breakUntil, null);
  }

  void _arm() {
    _timer?.cancel();
    final left = _until.value!.difference(now());
    _timer = Timer(left.isNegative ? Duration.zero : left, stop);
  }
}
