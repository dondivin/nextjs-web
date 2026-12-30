import 'dart:io';

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
// (both come with local_auth: the texts of the phone's own dialog)
// ignore: depend_on_referenced_packages
import 'package:local_auth_android/local_auth_android.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_darwin/local_auth_darwin.dart';

import '../app/app.locator.dart';
import 'logger_service.dart';

/// What came of asking the phone "is it you?"
enum OcUnlock {
  /// Face ID, fingerprint or the phone's passcode said yes
  yes,

  /// cancelled or refused
  no,

  /// this phone has no screen lock at all: there is nothing to ask with
  noPhoneLock,
}

/// The phone's own check (Face ID, fingerprint, passcode): the only code that talks to it. Tests replace it.
class PhoneLockService {
  static const _channel = MethodChannel('talkbie/app_lock');

  late final _auth = LocalAuthentication();

  /// Asks. [title]: the head of Android's dialog; [reason]: the line under it (iPhone shows only that, for Touch ID and
  /// the passcode). The passcode always works too, so a face that isn't recognised shuts nobody out.
  Future<OcUnlock> ask({required String title, required String reason, required String cancel}) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        authMessages: [AndroidAuthMessages(signInTitle: title, signInHint: '', cancelButton: cancel), IOSAuthMessages(cancelButton: cancel)],
        sensitiveTransaction: false,   // (no second "Confirm" after a face)
        persistAcrossBackgrounding: true,
      );
      return ok ? OcUnlock.yes : OcUnlock.no;
    } on LocalAuthException catch (e) {
      if (e.code == LocalAuthExceptionCode.noCredentialsSet) return await _bare() ? OcUnlock.noPhoneLock : OcUnlock.no;
      if (e.code != LocalAuthExceptionCode.userCanceled) locator<LoggerService>().warn('app lock: ${e.code.name}', e);
      return OcUnlock.no;
    } catch (e) {
      locator<LoggerService>().warn('app lock: the phone could not ask', e);
      return OcUnlock.no;
    }
  }

  /// Checked a second way, because this answer opens the app: the phone really has no passcode, face or fingerprint.
  Future<bool> _bare() async => !await _auth.isDeviceSupported();

  /// Android: no screenshot, recording or recent-apps picture while a view-once photo is open. An iPhone can't forbid
  /// screenshots.
  Future<void> secureScreen(bool on) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('secure', on);
    } catch (e) {
      locator<LoggerService>().warn('screen not secured', e);
    }
  }

  /// Android: no picture of the chats in the list of recent apps (MainActivity). iPhone: `OcLockGate` covers it.
  Future<void> hideInRecents(bool on) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('hideInRecents', on);
    } catch (e) {
      locator<LoggerService>().warn('app lock: recent apps not changed', e);
    }
  }
}
