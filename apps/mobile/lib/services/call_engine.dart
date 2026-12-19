import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'api/generated/api_models.g.dart';

/// How the link between the two phones stands.
enum OcCallLink { connecting, connected, lost, failed }

/// One look at the link's health (round trip and lost sound packets since the last look).
class OcCallQuality {
  const OcCallQuality({this.rtt, this.loss, this.receiving = true});

  /// round trip in seconds, when known
  final double? rtt;

  /// share of their sound packets lost since the last look (0–1), when known
  final double? loss;

  /// their sound still arrives
  final bool receiving;

  /// worse than a call stays pleasant with (WhatsApp shows "Poor connection" around here)
  bool get poor => !receiving || (rtt ?? 0) > .45 || (loss ?? 0) > .08;
}

/// Where the call's sound goes.
enum OcAudioKind { earpiece, speaker, wired, bluetooth }

/// One place the sound can go: the phone's earpiece, its speaker, a wired headset, a Bluetooth one ([name]: what the
/// phone calls it, "AirPods Pro").
class OcAudioOut {
  const OcAudioOut(this.kind, {required this.id, this.name});

  final OcAudioKind kind;
  final String id;
  final String? name;

  @override
  bool operator ==(Object other) => other is OcAudioOut && other.kind == kind && other.id == id;
  @override
  int get hashCode => Object.hash(kind, id);
}

/// Sharing the screen was not started (refused, or the phone can't).
class OcShareRefused implements Exception {
  const OcShareRefused();
}

/// The media part of a call: the two phones talk directly (WebRTC, encrypted by them); the server only rings and
/// passes the offer, the answer and the network candidates. [CallService] drives it; tests give a fake one.
abstract class OcCallEngine {
  /// a network candidate of this phone, to pass to the other one
  void Function(ApiIceCandidate candidate)? onCandidate;

  /// the link changed (connected: the call has started)
  void Function(OcCallLink link)? onLink;

  /// the other phone's camera started or stopped
  VoidCallback? onRemoteVideo;

  /// a headset came or went (read [outputs] again)
  VoidCallback? onOutputs;

  /// a short note from the other phone over the call itself: {"cam": bool}, {"share": bool}
  void Function(Map<String, Object?> note)? onNote;

  /// the phone stopped my screen sharing by itself (its own Stop button)
  VoidCallback? onShareEnded;

  /// the other phone's picture, by its WebRTC id (iPhone draws it itself in the small window over other apps)
  String? get remoteVideoTrack => null;

  /// Where the sound can go now (empty: only the speaker switch).
  Future<List<OcAudioOut>> outputs() async => const [];

  /// Send the sound to [out].
  Future<void> route(OcAudioOut out) => setSpeaker(out.kind == OcAudioKind.speaker);

  /// Tell the other phone something ([onNote] there); kept and sent again once the link is open.
  void note(Map<String, Object?> note) {}

  /// Add my camera to a call that had none (a voice call turning into video): the new offer to send.
  Future<String?> addCamera() async => null;

  /// Send my screen instead of my camera: a new offer to send when the call had no picture yet, else null.
  /// Throws [OcShareRefused] when it can't start. [title] / [text]: the notice Android shows meanwhile.
  Future<String?> startShare({required String title, required String text}) async => null;

  /// Back to my camera (or no picture in a voice call).
  Future<void> stopShare() async {}

  /// Open the microphone (and the camera for a video call) and prepare the link through [ice].
  Future<void> open({required List<ApiIceServer> ice, required bool video});

  /// The offer to send (the caller).
  Future<String> offer();

  /// The answer to an offer (the one called, or a change during the call).
  Future<String> answer(String offer);

  /// The other phone's answer to my offer.
  Future<void> accept(String answer);

  /// The other phone's network candidates (kept until its offer or answer is set).
  Future<void> addCandidates(List<ApiIceCandidate> candidates);

  /// A new offer that looks for a new path (the network changed or the link dropped): the call goes on without
  /// hanging up.
  Future<String> restart();

  /// How the link is doing now.
  Future<OcCallQuality> quality();

  void setMuted(bool muted);
  void setCamera(bool on);
  Future<void> flip();
  Future<void> setSpeaker(bool on);

  /// the other phone's picture (an empty box until it sends video), and mine
  /// [whole]: all of their picture, with bars if needed (a shared screen), not cropped to fill
  Widget remoteView({bool whole = false});
  Widget localView();
  bool get remoteHasVideo;

  /// Stop the microphone, the camera and the link.
  Future<void> close();
}

/// The real engine (flutter_webrtc).
class WebrtcCallEngine extends OcCallEngine {
  RTCPeerConnection? _pc;
  MediaStream? _local;
  final _remote = RTCVideoRenderer(), _mine = RTCVideoRenderer();
  bool _renderers = false, _remoteSet = false, _remoteVideo = false;
  final _waiting = <ApiIceCandidate>[];

  // the camera's or the screen's picture going out, and the camera track kept while the screen is shared
  RTCRtpSender? _videoSender;
  MediaStreamTrack? _camera;
  MediaStream? _screen;

  // short notes between the two phones, over the call (a data channel both sides make the same way)
  RTCDataChannel? _notes;
  final _said = <String, Object?>{};

  @override
  bool get remoteHasVideo => _remoteVideo;

  String? _remoteTrack;
  @override
  String? get remoteVideoTrack => _remoteTrack;

  @override
  Future<void> open({required List<ApiIceServer> ice, required bool video}) async {
    if (!_renderers) {
      await _remote.initialize();
      await _mine.initialize();
      _renderers = true;
    }
    _local = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': video ? {'facingMode': 'user', 'width': 1280, 'height': 720} : false,
    });
    _mine.srcObject = _local;
    final pc = _pc = await createPeerConnection({
      'iceServers': [
        for (final s in ice) {'urls': s.urls, if (s.username != null) 'username': s.username, if (s.credential != null) 'credential': s.credential},
      ],
      'sdpSemantics': 'unified-plan',
    });
    // (negotiated: made the same on both phones before the offer and the answer, so neither waits for the other)
    final notes = _notes = await pc.createDataChannel('notes', RTCDataChannelInit()
      ..negotiated = true
      ..id = 0);
    notes.onMessage = (m) {
      try {
        final v = jsonDecode(m.text);
        if (v is Map<String, Object?>) onNote?.call(v);
      } catch (_) {}
    };
    notes.onDataChannelState = (st) {
      if (st == RTCDataChannelState.RTCDataChannelOpen && _said.isNotEmpty) _send(_said);
    };
    navigator.mediaDevices.ondevicechange = (_) => onOutputs?.call();
    for (final t in _local!.getTracks()) {
      final sender = await pc.addTrack(t, _local!);
      if (t.kind == 'video') {
        _videoSender = sender;
        _camera = t;
      }
      // on a weak line keep the picture moving smoothly and lower its sharpness first (a call, not a film)
      if (t.kind == 'video') {
        try {
          final params = sender.parameters..degradationPreference = RTCDegradationPreference.MAINTAIN_FRAMERATE;
          await sender.setParameters(params);
        } catch (_) {
          // (an older phone without the setting: WebRTC balances by itself)
        }
      }
    }
    pc.onIceCandidate = (c) {
      final s = c.candidate;
      if (s == null || s.isEmpty) return;
      onCandidate?.call(ApiIceCandidate(candidate: s, sdpMid: c.sdpMid, sdpMLineIndex: c.sdpMLineIndex));
    };
    pc.onTrack = (e) {
      if (e.streams.isNotEmpty) _remote.srcObject = e.streams.first;
      if (e.track.kind == 'video') {
        _remoteVideo = true;
        _remoteTrack = e.track.id;
        onRemoteVideo?.call();
      }
    };
    pc.onConnectionState = (s) => switch (s) {
          RTCPeerConnectionState.RTCPeerConnectionStateConnected => onLink?.call(OcCallLink.connected),
          RTCPeerConnectionState.RTCPeerConnectionStateDisconnected => onLink?.call(OcCallLink.lost),
          RTCPeerConnectionState.RTCPeerConnectionStateFailed => onLink?.call(OcCallLink.failed),
          _ => null,
        };
    // a voice call goes to the earpiece, a video call to the speaker (as on other phones)
    await Helper.setSpeakerphoneOn(video);
  }

  @override
  Future<String> offer() async {
    final pc = _pc!;
    final o = await pc.createOffer({});
    await pc.setLocalDescription(o);
    return o.sdp!;
  }

  @override
  Future<String> answer(String offer) async {
    final pc = _pc!;
    await pc.setRemoteDescription(RTCSessionDescription(offer, 'offer'));
    await _flush();
    final a = await pc.createAnswer({});
    await pc.setLocalDescription(a);
    return a.sdp!;
  }

  @override
  Future<void> accept(String answer) async {
    await _pc?.setRemoteDescription(RTCSessionDescription(answer, 'answer'));
    await _flush();
  }

  Future<void> _flush() async {
    _remoteSet = true;
    final list = [..._waiting];
    _waiting.clear();
    await addCandidates(list);
  }

  @override
  Future<void> addCandidates(List<ApiIceCandidate> candidates) async {
    if (!_remoteSet || _pc == null) {
      _waiting.addAll(candidates);
      return;
    }
    for (final c in candidates) {
      try {
        await _pc!.addCandidate(RTCIceCandidate(c.candidate, c.sdpMid, c.sdpMLineIndex));
      } catch (_) {
        // (a candidate the link can't use: the others carry the call)
      }
    }
  }

  @override
  Future<String> restart() async {
    final pc = _pc!;
    final o = await pc.createOffer({'iceRestart': true});
    await pc.setLocalDescription(o);
    return o.sdp!;
  }

  int? _lost, _got;

  @override
  Future<OcCallQuality> quality() async {
    final pc = _pc;
    if (pc == null) return const OcCallQuality();
    double? rtt, loss;
    var receiving = true;
    for (final r in await pc.getStats()) {
      final v = r.values;
      if (r.type == 'candidate-pair' && v['state'] == 'succeeded' && v['nominated'] == true && v['currentRoundTripTime'] is num) {
        rtt = (v['currentRoundTripTime'] as num).toDouble();
      } else if (r.type == 'inbound-rtp' && v['kind'] == 'audio' && v['packetsReceived'] is num) {
        final got = (v['packetsReceived'] as num).toInt(), lost = ((v['packetsLost'] as num?) ?? 0).toInt();
        if (_got != null) {
          final dGot = got - _got!, dLost = lost - (_lost ?? 0);
          receiving = dGot > 0;
          if (dGot + dLost > 0) loss = dLost / (dGot + dLost);
        }
        _got = got;
        _lost = lost;
      }
    }
    return OcCallQuality(rtt: rtt, loss: loss, receiving: receiving);
  }

  @override
  void setMuted(bool muted) {
    for (final t in _local?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
  }

  @override
  void setCamera(bool on) {
    for (final t in _local?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = on;
    }
  }

  @override
  Future<void> flip() async {
    final v = _local?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (v.isNotEmpty) await Helper.switchCamera(v.first);
  }

  @override
  Future<void> setSpeaker(bool on) => Helper.setSpeakerphoneOn(on);

  // ---- where the sound goes ----
  String? _builtInMic;

  @override
  Future<List<OcAudioOut>> outputs() async {
    final all = await navigator.mediaDevices.enumerateDevices();
    if (Platform.isIOS) {
      // (iPhone: a headset is chosen through its microphone; the earpiece and the speaker are always there)
      final out = <OcAudioOut>[const OcAudioOut(OcAudioKind.earpiece, id: 'Receiver'), const OcAudioOut(OcAudioKind.speaker, id: 'Speaker')];
      for (final d in all.where((d) => d.kind == 'audioinput')) {
        switch (d.groupId) {
          case 'BluetoothHFP':
            out.add(OcAudioOut(OcAudioKind.bluetooth, id: d.deviceId, name: d.label));
          case 'HeadsetMic':
            out.add(OcAudioOut(OcAudioKind.wired, id: d.deviceId));
          case 'MicrophoneBuiltIn':
            _builtInMic = d.deviceId;
        }
      }
      return out;
    }
    return [
      for (final d in all.where((d) => d.kind == 'audiooutput'))
        if (switch (d.deviceId) {
          'earpiece' => OcAudioKind.earpiece,
          'speaker' => OcAudioKind.speaker,
          'wired-headset' => OcAudioKind.wired,
          'bluetooth' => OcAudioKind.bluetooth,
          _ => null,
        } case final k?)
          OcAudioOut(k, id: d.deviceId, name: k == OcAudioKind.bluetooth ? d.label : null),
    ];
  }

  @override
  Future<void> route(OcAudioOut out) async {
    if (!Platform.isIOS) return Helper.selectAudioOutput(out.id);
    if (out.kind == OcAudioKind.speaker) return Helper.selectAudioOutput('Speaker');
    await Helper.selectAudioOutput('Receiver');   // (any other name: no speaker override)
    final mic = out.kind == OcAudioKind.earpiece ? _builtInMic : out.id;
    if (mic != null) await Helper.selectAudioInput(mic);
  }

  // ---- notes to the other phone ----
  @override
  void note(Map<String, Object?> note) {
    _said.addAll(note);
    _send(note);
  }

  void _send(Map<String, Object?> note) {
    final c = _notes;
    if (c == null || c.state != RTCDataChannelState.RTCDataChannelOpen) return;
    unawaited(c.send(RTCDataChannelMessage(jsonEncode(note))).catchError((_) {}));
  }

  // ---- a picture added during the call ----
  Future<String> _newOffer() async {
    final o = await _pc!.createOffer({});
    await _pc!.setLocalDescription(o);
    return o.sdp!;
  }

  @override
  Future<String?> addCamera() async {
    final pc = _pc, local = _local;
    if (pc == null || local == null) return null;
    final cam = await navigator.mediaDevices.getUserMedia({'audio': false, 'video': {'facingMode': 'user', 'width': 1280, 'height': 720}});
    final t = cam.getVideoTracks().first;
    await local.addTrack(t);
    _mine.srcObject = local;
    _camera = t;
    if (_videoSender != null) {
      // (the screen is shared now: the camera waits; or a sender left from before: use it again)
      if (_screen == null) await _videoSender!.replaceTrack(t);
      return null;
    }
    _videoSender = await pc.addTrack(t, local);
    return _newOffer();
  }

  // ---- sharing the screen ----
  static const _phone = MethodChannel('talkbie/call_screen');

  @override
  Future<String?> startShare({required String title, required String text}) async {
    final pc = _pc;
    if (pc == null) throw const OcShareRefused();
    MediaStream screen;
    try {
      if (Platform.isAndroid) {
        if (!await Helper.requestCapturePermission()) throw const OcShareRefused();
        // (Android wants a notice on screen for as long as the screen is recorded)
        await _phone.invokeMethod<void>('shareNotice', {'on': true, 'title': title, 'text': text});
        screen = await navigator.mediaDevices.getDisplayMedia({'audio': false, 'video': true});
      } else {
        // (iPhone: the phone's own "Start broadcast" sheet; the TalkBie Screen extension sends the picture)
        screen = await navigator.mediaDevices.getDisplayMedia({'audio': false, 'video': {'deviceId': 'broadcast'}});
      }
    } on OcShareRefused {
      rethrow;
    } catch (_) {
      if (Platform.isAndroid) await _phone.invokeMethod<void>('shareNotice', {'on': false}).catchError((_) {});
      throw const OcShareRefused();
    }
    final t = screen.getVideoTracks().first;
    _screen = screen;
    t.onEnded = () => onShareEnded?.call();
    if (_videoSender != null) {
      await _videoSender!.replaceTrack(t);
      return null;
    }
    _videoSender = await pc.addTrack(t, screen);
    return _newOffer();
  }

  @override
  Future<void> stopShare() async {
    final screen = _screen;
    if (screen == null) return;
    _screen = null;
    await _videoSender?.replaceTrack(_camera);
    for (final t in screen.getTracks()) {
      await t.stop();
    }
    await screen.dispose();
    if (Platform.isAndroid) await _phone.invokeMethod<void>('shareNotice', {'on': false}).catchError((_) {});
  }

  @override
  Widget remoteView({bool whole = false}) => RTCVideoView(
        _remote,
        objectFit: whole ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      );

  @override
  Widget localView() => RTCVideoView(_mine, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);

  @override
  Future<void> close() async {
    await stopShare();
    navigator.mediaDevices.ondevicechange = null;
    await _notes?.close().catchError((_) {});
    _notes = null;
    _said.clear();
    _videoSender = null;
    _camera = null;
    for (final t in _local?.getTracks() ?? const <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _local?.dispose();
    _local = null;
    await _pc?.close();
    _pc = null;
    _remote.srcObject = null;
    _mine.srcObject = null;
    _remoteSet = false;
    _remoteVideo = false;
    _remoteTrack = null;
    _got = null;
    _lost = null;
    _waiting.clear();
  }
}
