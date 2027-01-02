import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'api/generated/api_models.g.dart';
import 'call_engine.dart';
import 'peer_link.dart';

/// The media part of a group call: one direct link to each person in it (WebRTC, encrypted by the phones), all sending
/// the same microphone and camera. [GroupCallService] says who to link to; tests give a fake one.
abstract class OcGroupEngine extends OcSoundEngine {
  /// a network candidate of mine for [uid]
  void Function(String uid, ApiIceCandidate candidate)? onCandidate;

  /// the link to [uid] changed
  void Function(String uid, OcCallLink link)? onLink;

  /// a picture came or went (draw again)
  VoidCallback? onPictures;

  /// Before [open]: go on with this microphone and camera (a one-to-one call that became this one), not with new ones.
  void take(MediaStream mine) {}

  /// Open the microphone, and the camera when [video].
  Future<void> open({required List<ApiIceServer> ice, required bool video});

  /// A new link to [uid] (an old one goes): the offer to send.
  Future<String> offer(String uid);

  /// [uid] offers a new link (an old one goes): the answer to send.
  Future<String> answer(String uid, String offer);

  /// [uid]'s answer to my offer.
  Future<void> accept(String uid, String answer);
  Future<void> addCandidates(String uid, List<ApiIceCandidate> candidates);

  /// [uid] left, or comes back with a new link.
  Future<void> drop(String uid);

  void setMuted(bool muted);

  /// Turn my camera on or off for everybody (off: the camera itself stops).
  Future<void> setCamera(bool on);
  Future<void> flip();

  /// How each link is doing (round trip, lost sound, how loud they are).
  Future<Map<String, OcCallQuality>> quality();

  /// [uid]'s picture; null until it comes
  Widget? view(String uid);
  Widget? localView();

  Future<void> close();
}

class _Peer {
  OcPeerLink? link;
  final picture = RTCVideoRenderer();
  bool ready = false, video = false;
  RTCRtpSender? camera;
}

/// The real engine (flutter_webrtc).
class WebrtcGroupEngine extends OcGroupEngine with WebrtcSound {
  List<ApiIceServer> _ice = const [];
  MediaStream? _local;
  MediaStreamTrack? _camera;
  final _mine = RTCVideoRenderer();
  bool _mineReady = false, _closed = false, _muted = false;
  final _peers = <String, _Peer>{};

  /// (a call to eight sends its picture seven times: small and smooth, not sharp)
  static const _picture = {'facingMode': 'user', 'width': 640, 'height': 480, 'frameRate': 24};
  static const _maxBitrate = 350000;

  // what happens to one person's link happens in order (an offer, their candidates, a drop), whatever arrives meanwhile
  final _turns = <String, Future<void>>{};
  Future<T> _turn<T>(String uid, Future<T> Function() run) {
    final mine = (_turns[uid] ?? Future<void>.value()).then((_) => run());
    _turns[uid] = mine.then((_) {}, onError: (_) {});
    return mine;
  }

  MediaStream? _taken;
  @override
  void take(MediaStream mine) => _taken = mine;

  @override
  Future<void> open({required List<ApiIceServer> ice, required bool video}) async {
    _ice = ice;
    await _mine.initialize();
    _mineReady = true;
    final taken = _taken;
    _taken = null;
    final local = taken ?? await navigator.mediaDevices.getUserMedia({'audio': true, 'video': video ? _picture : false});
    if (taken != null) {
      for (final t in taken.getVideoTracks()) {
        if (video) {
          t.enabled = true;
        } else {
          await taken.removeTrack(t);   // (a camera that was only switched off: here it stops)
          await t.stop();
        }
      }
    }
    if (_closed) return _release(local);
    _local = local;
    _camera = local.getVideoTracks().firstOrNull;
    _mine.srcObject = local;
    navigator.mediaDevices.ondevicechange = (_) => onOutputs?.call();
    setMuted(_muted);
    if (taken == null) await Helper.setSpeakerphoneOn(video);
  }

  Future<_Peer> _fresh(String uid) async {
    await _forget(uid);
    final peer = _Peer();
    await peer.picture.initialize();
    peer.ready = true;
    final link = peer.link = await OcPeerLink.make(
      _ice,
      onCandidate: (c) {
        if (_peers[uid] == peer) onCandidate?.call(uid, c);
      },
      onLink: (l) {
        if (_peers[uid] == peer) onLink?.call(uid, l);
      },
    );
    link.pc.onTrack = (e) {
      if (e.streams.isNotEmpty) peer.picture.srcObject = e.streams.first;
      if (e.track.kind == 'video') peer.video = true;
      onPictures?.call();
    };
    if (_closed || _local == null) {
      await _end(peer);
      throw StateError('the call is over');
    }
    _peers[uid] = peer;
    return peer;
  }

  /// my camera goes out on [sender] (or nothing, while it is off), kept light
  Future<void> _sendCamera(_Peer peer, RTCRtpSender sender) async {
    peer.camera = sender;
    await sender.replaceTrack(_camera);
    try {
      final params = sender.parameters..degradationPreference = RTCDegradationPreference.MAINTAIN_FRAMERATE;
      for (final e in params.encodings ?? const <RTCRtpEncoding>[]) {
        e.maxBitrate = _maxBitrate;
      }
      await sender.setParameters(params);
    } catch (_) {
      // (an older phone without the setting: WebRTC balances by itself)
    }
  }

  // The offer always has room for a sound and a picture both ways: a camera turned on later needs no new offer.
  @override
  Future<String> offer(String uid) => _turn(uid, () async {
        final peer = await _fresh(uid), pc = peer.link!.pc, local = _local!;
        await pc.addTrack(local.getAudioTracks().first, local);
        final t = await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv, streams: [local]),
        );
        await _sendCamera(peer, t.sender);
        return peer.link!.offer();
      });

  @override
  Future<String> answer(String uid, String offer) => _turn(uid, () async {
        final peer = await _fresh(uid), pc = peer.link!.pc, local = _local!;
        await pc.addTrack(local.getAudioTracks().first, local);
        return peer.link!.answer(offer, before: () async {
          for (final t in await pc.getTransceivers()) {
            if (t.receiver.track?.kind != 'video') continue;
            await t.setDirection(TransceiverDirection.SendRecv);
            await t.sender.setStreams([local]);
            await _sendCamera(peer, t.sender);
          }
        });
      });

  @override
  Future<void> accept(String uid, String answer) => _turn(uid, () async => _peers[uid]?.link?.accept(answer));

  @override
  Future<void> addCandidates(String uid, List<ApiIceCandidate> candidates) => _turn(uid, () async => _peers[uid]?.link?.addCandidates(candidates));

  @override
  Future<void> drop(String uid) => _turn(uid, () => _forget(uid));

  Future<void> _forget(String uid) async {
    final peer = _peers.remove(uid);
    if (peer == null) return;
    onPictures?.call();
    await _end(peer);
  }

  Future<void> _end(_Peer peer) async {
    try {
      await peer.link?.close();
    } catch (_) {}
    if (!peer.ready) return;
    peer.picture.srcObject = null;
    // (the screen lets go of it first)
    Timer(const Duration(milliseconds: 500), () => unawaited(peer.picture.dispose()));
  }

  @override
  void setMuted(bool muted) {
    _muted = muted;
    for (final t in _local?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
  }

  @override
  Future<void> setCamera(bool on) async {
    final local = _local;
    if (local == null || on == (_camera != null)) return;
    if (on) {
      final cam = await navigator.mediaDevices.getUserMedia({'audio': false, 'video': _picture});
      if (_closed) return _release(cam);
      _camera = cam.getVideoTracks().first;
      await local.addTrack(_camera!);
      _mine.srcObject = local;
      await _everyCamera();
    } else {
      final was = _camera!;
      _camera = null;
      await _everyCamera();
      await local.removeTrack(was);
      await was.stop();
    }
    onPictures?.call();
  }

  Future<void> _everyCamera() => Future.wait([
        for (final uid in [..._peers.keys])
          _turn(uid, () async => _peers[uid]?.camera?.replaceTrack(_camera)).catchError((Object _) {}),
      ]);

  @override
  Future<void> flip() async {
    final c = _camera;
    if (c != null) await Helper.switchCamera(c);
  }

  @override
  Future<Map<String, OcCallQuality>> quality() async => {
        for (final e in [..._peers.entries])
          if (e.value.link case final link?) e.key: await link.quality(),
      };

  Widget _draw(RTCVideoRenderer r, {bool mirror = false}) => RTCVideoView(r, mirror: mirror, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);

  @override
  Widget? view(String uid) {
    final peer = _peers[uid];
    return peer != null && peer.video ? _draw(peer.picture) : null;
  }

  @override
  Widget? localView() => _camera != null && _mineReady ? _draw(_mine, mirror: true) : null;

  Future<void> _release(MediaStream s) async {
    for (final t in s.getTracks()) {
      await t.stop();
    }
    await s.dispose();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    navigator.mediaDevices.ondevicechange = null;
    for (final uid in [..._peers.keys]) {
      await _forget(uid);
    }
    final local = _local ?? _taken;
    _local = _taken = null;
    _camera = null;
    if (local != null) await _release(local);
    if (_mineReady) {
      _mine.srcObject = null;
      Timer(const Duration(milliseconds: 500), () => unawaited(_mine.dispose()));
    }
  }
}
