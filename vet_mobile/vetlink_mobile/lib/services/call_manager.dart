import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import 'api_client.dart';

/// WebRTC call manager for mobile, mirroring the web `CallManager`.
///
/// Uses the backend STOMP signaling server at `/ws-call`:
///  - publishes to `/app/call/{offer|answer|ice-candidate|reject|end|ping}`
///  - subscribes to `/queue/user/{userId}/{offer|answer|ice-candidate|call-rejected|call-ended|pong}`
class CallManager {
  CallManager(this.userId);

  final int userId;

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  StompClient? _stomp;
  bool _stompReady = false;
  Completer<void> _ready = Completer<void>();

  int? _callId;
  int? _remoteUserId;
  bool _videoEnabled = false;

  final List<RTCIceCandidate> _iceQueue = [];
  Timer? _pingTimer;
  Timer? _offerResendTimer;
  RTCSessionDescription? _pendingOffer;
  bool _answered = false;
  bool _disposed = false;

  // Callbacks
  void Function(MediaStream stream)? onLocalStream;
  void Function(MediaStream stream)? onRemoteStream;
  void Function()? onCallEnded;
  void Function()? onCallConnected;
  void Function()? onCallAnswered;
  void Function(String error)? onError;

  static String _wsUrl() {
    final base = defaultApiBase.replaceFirst(RegExp(r'/api/?$'), '');
    final proto = base.startsWith('https://') ? 'wss://' : 'ws://';
    final host = base.replaceFirst(RegExp(r'^https?://'), '');
    return '$proto$host/ws-call';
  }

  Future<void> connect() async {
    if (_stomp != null) return;
    _stomp = StompClient(
      config: StompConfig(
        url: _wsUrl(),
        reconnectDelay: const Duration(seconds: 5),
        onConnect: _onStompConnect,
        onWebSocketError: (dynamic e) => onError?.call('Signaling connection error'),
        onStompError: (StompFrame f) => onError?.call('Signaling error: ${f.body}'),
        onDisconnect: (_) => _stompReady = false,
      ),
    );
    _stomp!.activate();
  }

  void _onStompConnect(StompFrame frame) {
    _stompReady = true;
    if (!_ready.isCompleted) _ready.complete();
    _subscribe('offer', _handleSignal);
    _subscribe('answer', _handleSignal);
    _subscribe('ice-candidate', _handleSignal);
    _subscribe('call-rejected', _handleSignal);
    _subscribe('call-ended', _handleSignal);
    _subscribe('pong', _handleSignal);
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_stompReady) {
        _send({'type': 'ping', 'fromUserId': userId, 'toUserId': 0, 'callId': 0});
      }
    });
  }

  void _subscribe(String suffix, void Function(Map<String, dynamic>) cb) {
    _stomp?.subscribe(
      destination: '/queue/user/$userId/$suffix',
      callback: (StompFrame frame) {
        if (frame.body == null || frame.body!.isEmpty) return;
        try {
          cb(Map<String, dynamic>.from(jsonDecode(frame.body!) as Map));
        } catch (_) {}
      },
    );
  }

  Future<void> _waitReady() async {
    if (_stompReady) return;
    await Future.any([
      _ready.future,
      Future.delayed(const Duration(seconds: 6), () => throw Exception('Signaling server unavailable')),
    ]);
  }

  Future<void> _send(Map<String, dynamic> message) async {
    await _waitReady();
    const destinations = {
      'offer': '/app/call/offer',
      'answer': '/app/call/answer',
      'ice-candidate': '/app/call/ice-candidate',
      'call-rejected': '/app/call/reject',
      'call-ended': '/app/call/end',
      'ping': '/app/call/ping',
    };
    final dest = destinations[message['type']];
    if (dest == null || !_stompReady) return;
    _stomp?.send(destination: dest, body: jsonEncode(message));
  }

  Future<void> _getLocalMedia(bool enableVideo) async {
    final constraints = {
      'audio': true,
      'video': enableVideo
          ? {
              'mandatory': {'minWidth': '640', 'minHeight': '480', 'minFrameRate': '24'},
              'facingMode': 'user',
            }
          : false,
    };
    _localStream = await navigator.mediaDevices.getUserMedia(constraints);
    onLocalStream?.call(_localStream!);
  }

  Future<void> _createPeerConnection() async {
    final config = {
      'iceServers': [
        {
          'urls': ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'],
        },
      ],
    };
    final pc = await createPeerConnection(config);

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (_remoteUserId == null || _callId == null) return;
      _send({
        'type': 'ice-candidate',
        'fromUserId': userId,
        'toUserId': _remoteUserId,
        'callId': _callId,
        'iceCandidate': {
          'candidate': candidate.candidate ?? '',
          'sdpMLineIndex': (candidate.sdpMLineIndex ?? 0).toString(),
          'sdpMid': candidate.sdpMid ?? '',
        },
      });
    };

    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        onRemoteStream?.call(_remoteStream!);
      }
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        onCallConnected?.call();
      }
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        onError?.call('Connection failed');
      }
    };

    _pc = pc;
  }

  void _addLocalTracks() {
    final stream = _localStream;
    if (stream == null || _pc == null) return;
    for (final track in stream.getTracks()) {
      _pc!.addTrack(track, stream);
    }
  }

  /// Caller side.
  Future<void> initiateCall({required int recipientId, required int callId, bool enableVideo = false}) async {
    try {
      _remoteUserId = recipientId;
      _callId = callId;
      _videoEnabled = enableVideo;
      await connect();
      await _waitReady();
      await _getLocalMedia(enableVideo);
      await _createPeerConnection();
      _addLocalTracks();

      final offer = await _pc!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': enableVideo,
      });
      await _pc!.setLocalDescription(offer);

      final msg = {
        'type': 'offer',
        'fromUserId': userId,
        'toUserId': recipientId,
        'callId': callId,
        'sdp': offer.sdp,
        'videoEnabled': enableVideo,
      };
      await _send(msg);

      // The callee may connect to signaling slightly after the offer is sent
      // (mobile opens the call screen on accept). Resend the offer until an
      // answer arrives, to bridge that timing gap.
      _offerResendTimer?.cancel();
      var attempts = 0;
      _offerResendTimer = Timer.periodic(const Duration(seconds: 2), (t) {
        if (_disposed || _answered || attempts >= 12) {
          t.cancel();
          return;
        }
        attempts++;
        _send(msg);
      });
    } catch (e) {
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
      await endCall();
    }
  }

  /// Callee side. Connects, then waits for/uses the incoming offer to answer.
  Future<void> acceptCall({required int callerId, required int callId, bool enableVideo = false}) async {
    try {
      _remoteUserId = callerId;
      _callId = callId;
      _videoEnabled = enableVideo;
      await connect();
      await _waitReady();
      await _getLocalMedia(enableVideo);
      await _createPeerConnection();
      _addLocalTracks();

      // If the offer already arrived, answer immediately.
      if (_pendingOffer != null) {
        await _answerOffer(_pendingOffer!);
      }
    } catch (e) {
      onError?.call(e.toString().replaceFirst('Exception: ', ''));
      await endCall();
    }
  }

  Future<void> _answerOffer(RTCSessionDescription offer) async {
    if (_pc == null || _answered) return;
    await _pc!.setRemoteDescription(offer);
    final answer = await _pc!.createAnswer();
    await _pc!.setLocalDescription(answer);
    _answered = true;
    await _processIceQueue();
    await _send({
      'type': 'answer',
      'fromUserId': userId,
      'toUserId': _remoteUserId,
      'callId': _callId,
      'sdp': answer.sdp,
      'videoEnabled': _videoEnabled,
    });
  }

  void _handleSignal(Map<String, dynamic> m) {
    switch (m['type']) {
      case 'offer':
        _onRemoteOffer(m);
        break;
      case 'answer':
        _onRemoteAnswer(m);
        break;
      case 'ice-candidate':
        _onRemoteIce(m);
        break;
      case 'call-rejected':
      case 'call-ended':
        _remoteEnded();
        break;
    }
  }

  Future<void> _onRemoteOffer(Map<String, dynamic> m) async {
    final sdp = m['sdp']?.toString();
    if (sdp == null) return;
    _remoteUserId ??= (m['fromUserId'] as num?)?.toInt();
    _callId ??= (m['callId'] as num?)?.toInt();
    final offer = RTCSessionDescription(sdp, 'offer');
    if (_pc == null) {
      // Offer arrived before acceptCall() finished setup; remember it.
      _pendingOffer = offer;
      return;
    }
    if (!_answered) {
      await _answerOffer(offer);
    }
  }

  Future<void> _onRemoteAnswer(Map<String, dynamic> m) async {
    final sdp = m['sdp']?.toString();
    if (sdp == null || _pc == null) return;
    _offerResendTimer?.cancel();
    _answered = true;
    await _pc!.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));
    await _processIceQueue();
    onCallAnswered?.call();
  }

  Future<void> _onRemoteIce(Map<String, dynamic> m) async {
    final ice = m['iceCandidate'];
    if (ice is! Map) return;
    final candidate = RTCIceCandidate(
      ice['candidate']?.toString() ?? '',
      ice['sdpMid']?.toString(),
      int.tryParse(ice['sdpMLineIndex']?.toString() ?? '0') ?? 0,
    );
    final pc = _pc;
    if (pc == null) return;
    final remoteSet = (await pc.getRemoteDescription()) != null;
    if (remoteSet) {
      await pc.addCandidate(candidate);
    } else {
      _iceQueue.add(candidate);
    }
  }

  Future<void> _processIceQueue() async {
    while (_iceQueue.isNotEmpty) {
      final c = _iceQueue.removeAt(0);
      try {
        await _pc?.addCandidate(c);
      } catch (_) {}
    }
  }

  void _remoteEnded() {
    _cleanup();
    onCallEnded?.call();
  }

  void rejectCall({required int callerId, required int callId}) {
    _send({'type': 'call-rejected', 'fromUserId': userId, 'toUserId': callerId, 'callId': callId});
  }

  Future<void> endCall() async {
    if (_remoteUserId != null && _callId != null) {
      await _send({'type': 'call-ended', 'fromUserId': userId, 'toUserId': _remoteUserId, 'callId': _callId});
    }
    _cleanup();
  }

  void toggleAudio(bool enabled) {
    _localStream?.getAudioTracks().forEach((t) => t.enabled = enabled);
  }

  void toggleVideo(bool enabled) {
    _localStream?.getVideoTracks().forEach((t) => t.enabled = enabled);
    _videoEnabled = enabled;
  }

  Future<void> switchCamera() async {
    final track = _localStream?.getVideoTracks();
    if (track != null && track.isNotEmpty) {
      await Helper.switchCamera(track.first);
    }
  }

  MediaStream? get localStream => _localStream;
  MediaStream? get remoteStream => _remoteStream;

  void _cleanup() {
    _offerResendTimer?.cancel();
    _offerResendTimer = null;
    _pc?.close();
    _pc = null;
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _localStream = null;
    _remoteStream = null;
    _iceQueue.clear();
    _pendingOffer = null;
    _answered = false;
  }

  void dispose() {
    _disposed = true;
    _cleanup();
    _pingTimer?.cancel();
    _stomp?.deactivate();
    _stomp = null;
    if (!_ready.isCompleted) _ready.complete();
    _ready = Completer<void>();
  }
}
