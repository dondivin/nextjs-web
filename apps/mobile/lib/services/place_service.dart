import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app.locator.dart';
import '../models/place.dart';
import 'logger_service.dart';

/// Why the phone can't say where it is.
enum OcPlaceProblem {
  /// location is turned off for the whole phone
  off,

  /// no answer in time (indoors, no signal)
  notFound,
}

/// one answer of a search: the place with its name, and where that is
typedef OcFoundPlace = ({OcPlace place, String address});

/// Where the phone is, once, when asked (Places.kt, Places.swift): never followed, nothing kept. Tests replace it.
class PlaceService {
  static const _channel = MethodChannel('talkbie/place');

  /// may the app ask? An approximate place counts too (Android 12+, iPhone).
  Future<bool> allowed() async {
    try {
      return await _channel.invokeMethod<bool>('allowed') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// iPhone: how the permission stands ("granted", "ask", "blocked"), after asking when [ask]. (Our own code, not the plugin's:
  /// that one also carries "always", which this app never wants.)
  Future<String> iPhonePermission({bool ask = false}) async {
    try {
      return await _channel.invokeMethod<String>('permission', ask) ?? 'blocked';
    } catch (_) {
      return 'blocked';
    }
  }

  /// where the phone is now, or why not (the phone gives up after 20 s)
  Future<({OcPlace? place, OcPlaceProblem? problem})> here() async {
    try {
      final place = OcPlace.parse(await _channel.invokeMethod<Object?>('here'));
      return (place: place, problem: place == null ? OcPlaceProblem.notFound : null);
    } on PlatformException catch (e) {
      return (place: null, problem: e.code == 'off' ? OcPlaceProblem.off : OcPlaceProblem.notFound);
    } catch (e) {
      locator<LoggerService>().warn('place: not found', e);
      return (place: null, problem: OcPlaceProblem.notFound);
    }
  }

  /// The street there, from the phone's own maps (Google's or Apple's service); null without a network.
  Future<String?> street(OcPlace p, String locale) async {
    try {
      final s = await _channel.invokeMethod<String>('street', {'lat': p.lat, 'lng': p.lng, 'locale': locale}).timeout(const Duration(seconds: 8));
      return s == null || s.trim().isEmpty ? null : s.trim();
    } catch (_) {
      return null;
    }
  }

  /// Places called [words], the ones around [near] first, from the phone's own maps; empty: none, or no network.
  Future<List<OcFoundPlace>> find(String words, String locale, {OcPlace? near}) async {
    try {
      final got = await _channel.invokeListMethod<Object?>('find', {'words': words, 'lat': near?.lat, 'lng': near?.lng, 'locale': locale}).timeout(const Duration(seconds: 10));
      return [
        for (final x in got ?? const <Object?>[])
          if (x is Map)
            if (OcPlace.parse(x) case final place?) (place: place, address: x['address'] is String ? (x['address'] as String).trim() : ''),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// who made the map, as its licence asks
  Future<void> credit() async {
    try {
      await launchUrl(Uri.https('www.openstreetmap.org', '/copyright'), mode: LaunchMode.externalApplication);
    } catch (_) {
      // (no browser)
    }
  }

  /// Shows it in the phone's maps; false: no app can.
  Future<bool> open(OcPlace p) async {
    for (final u in p.maps(iPhone: Platform.isIOS)) {
      try {
        if (await launchUrl(u, mode: LaunchMode.externalApplication)) return true;
      } catch (_) {
        // (no app for this one: the next)
      }
    }
    return false;
  }
}
