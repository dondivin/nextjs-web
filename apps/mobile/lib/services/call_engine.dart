import 'dart:async';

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

/// The media part of a call: the two phones talk directly (WebRTC, encrypted by them); the server only rings and
/// passes the offer, the answer and the network candidates. [CallService] drives it; tests give a fake one.
abstract class OcCallEngine {
  /// a network candidate of this phone, to pass to the other one
  void Function(ApiIceCandidate candidate)? onCandidate;

  /// the link changed (connected: the call has started)
  void Function(OcCallLink link)? onLink;

  /// the other phone's camera started or stopped
  VoidCallback? onRemoteVideo;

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
  Widget remoteView();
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

  @override
  bool get remoteHasVideo => _remoteVideo;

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
    for (final t in _local!.getTracks()) {
      final sender = await pc.addTrack(t, _local!);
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

  @override
  Widget remoteView() => RTCVideoView(_remote, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);

  @override
  Widget localView() => RTCVideoView(_mine, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);

  @override
  Future<void> close() async {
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
    _got = null;
    _lost = null;
    _waiting.clear();
  }
}
