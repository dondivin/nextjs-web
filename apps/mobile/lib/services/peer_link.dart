import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'api/generated/api_models.g.dart';
import 'call_engine.dart';

/// One direct link to another phone (WebRTC): the offer / answer steps, the network candidates in the right order, and
/// how healthy it is. A one-to-one call has one ([WebrtcCallEngine]), a group call one per person.
class OcPeerLink {
  OcPeerLink._(this.pc);

  final RTCPeerConnection pc;
  final _waiting = <ApiIceCandidate>[];
  bool _remoteSet = false;
  int? _lost, _got;

  static Future<OcPeerLink> make(
    List<ApiIceServer> ice, {
    required void Function(ApiIceCandidate candidate) onCandidate,
    required void Function(OcCallLink link) onLink,
  }) async {
    final pc = await createPeerConnection({
      'iceServers': [
        for (final s in ice) {'urls': s.urls, if (s.username != null) 'username': s.username, if (s.credential != null) 'credential': s.credential},
      ],
      'sdpSemantics': 'unified-plan',
    });
    pc.onIceCandidate = (c) {
      final s = c.candidate;
      if (s == null || s.isEmpty) return;
      onCandidate(ApiIceCandidate(candidate: s, sdpMid: c.sdpMid, sdpMLineIndex: c.sdpMLineIndex));
    };
    pc.onConnectionState = (s) => switch (s) {
          RTCPeerConnectionState.RTCPeerConnectionStateConnected => onLink(OcCallLink.connected),
          RTCPeerConnectionState.RTCPeerConnectionStateDisconnected => onLink(OcCallLink.lost),
          RTCPeerConnectionState.RTCPeerConnectionStateFailed => onLink(OcCallLink.failed),
          _ => null,
        };
    return OcPeerLink._(pc);
  }

  /// An offer to send. [restart]: look for a new path (the network changed).
  Future<String> offer({bool restart = false}) async {
    final o = await pc.createOffer({if (restart) 'iceRestart': true});
    await pc.setLocalDescription(o);
    return o.sdp!;
  }

  /// The answer to their offer. [before]: once their offer is read, before the answer is made (what I send back).
  Future<String> answer(String offer, {Future<void> Function()? before}) async {
    await pc.setRemoteDescription(RTCSessionDescription(offer, 'offer'));
    await _flush();
    await before?.call();
    final a = await pc.createAnswer({});
    await pc.setLocalDescription(a);
    return a.sdp!;
  }

  /// Their answer to my offer.
  Future<void> accept(String answer) async {
    await pc.setRemoteDescription(RTCSessionDescription(answer, 'answer'));
    await _flush();
  }

  Future<void> _flush() async {
    _remoteSet = true;
    final list = [..._waiting];
    _waiting.clear();
    await addCandidates(list);
  }

  /// Their network candidates (kept until their offer or answer is set).
  Future<void> addCandidates(List<ApiIceCandidate> candidates) async {
    if (!_remoteSet) {
      _waiting.addAll(candidates);
      return;
    }
    for (final c in candidates) {
      try {
        await pc.addCandidate(RTCIceCandidate(c.candidate, c.sdpMid, c.sdpMLineIndex));
      } catch (_) {
        // (a candidate the link can't use: the others carry the call)
      }
    }
  }

  Future<OcCallQuality> quality() async {
    double? rtt, loss, level;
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
        if (v['audioLevel'] is num) level = (v['audioLevel'] as num).toDouble();
      }
    }
    return OcCallQuality(rtt: rtt, loss: loss, receiving: receiving, level: level);
  }

  Future<void> close() => pc.close();
}
