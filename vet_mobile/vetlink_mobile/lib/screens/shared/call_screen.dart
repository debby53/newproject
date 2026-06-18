import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../services/call_manager.dart';
import '../../theme/app_colors.dart';

/// Full-screen WebRTC call UI for both caller and callee.
class CallScreen extends StatefulWidget {
  final int userId;
  final int peerId;
  final int callId;
  final String peerName;
  final bool video;

  /// When true this device is the caller (sends the offer). Otherwise it
  /// accepts an incoming call (answers the offer).
  final bool isCaller;

  const CallScreen({
    super.key,
    required this.userId,
    required this.peerId,
    required this.callId,
    required this.peerName,
    required this.video,
    required this.isCaller,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  late final CallManager _manager;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  bool _micOn = true;
  bool _camOn = true;
  bool _connected = false;
  bool _remoteReady = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _camOn = widget.video;
    _status = widget.isCaller ? 'Calling ${widget.peerName}...' : 'Connecting...';
    _init();
  }

  Future<void> _init() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();

    _manager = CallManager(widget.userId)
      ..onLocalStream = (stream) {
        if (!mounted) return;
        setState(() => _localRenderer.srcObject = stream);
      }
      ..onRemoteStream = (stream) {
        if (!mounted) return;
        setState(() {
          _remoteRenderer.srcObject = stream;
          _remoteReady = true;
        });
      }
      ..onCallConnected = () {
        if (!mounted) return;
        setState(() {
          _connected = true;
          _status = 'Connected';
        });
      }
      ..onCallAnswered = () {
        if (!mounted) return;
        setState(() => _status = 'Connected');
      }
      ..onCallEnded = () {
        if (!mounted) return;
        _showEndedAndPop('Call ended');
      }
      ..onError = (err) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      };

    try {
      if (widget.isCaller) {
        await _manager.initiateCall(
          recipientId: widget.peerId,
          callId: widget.callId,
          enableVideo: widget.video,
        );
      } else {
        await _manager.acceptCall(
          callerId: widget.peerId,
          callId: widget.callId,
          enableVideo: widget.video,
        );
      }
    } catch (e) {
      if (mounted) _showEndedAndPop(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showEndedAndPop(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  Future<void> _hangUp() async {
    await _manager.endCall();
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _manager.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _hangUp();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B141A),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: _remoteView()),
              if (widget.video)
                Positioned(
                  right: 16,
                  top: 16,
                  width: 110,
                  height: 150,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      color: Colors.black54,
                      child: (_camOn)
                          ? RTCVideoView(_localRenderer, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                          : const Center(child: Icon(Icons.videocam_off, color: Colors.white54)),
                    ),
                  ),
                ),
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Text(
                      widget.peerName,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(_status, style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 32,
                child: _controls(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _remoteView() {
    if (widget.video && _remoteReady) {
      return RTCVideoView(_remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 56,
            backgroundColor: AppColors.primary,
            child: Text(
              widget.peerName.isNotEmpty ? widget.peerName[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),
          Icon(_connected ? Icons.graphic_eq : Icons.wifi_tethering, color: Colors.white54, size: 28),
        ],
      ),
    );
  }

  Widget _controls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _circleButton(
          icon: _micOn ? Icons.mic : Icons.mic_off,
          color: _micOn ? Colors.white24 : Colors.white,
          iconColor: _micOn ? Colors.white : Colors.black,
          onTap: () {
            setState(() => _micOn = !_micOn);
            _manager.toggleAudio(_micOn);
          },
        ),
        if (widget.video) ...[
          const SizedBox(width: 18),
          _circleButton(
            icon: _camOn ? Icons.videocam : Icons.videocam_off,
            color: _camOn ? Colors.white24 : Colors.white,
            iconColor: _camOn ? Colors.white : Colors.black,
            onTap: () {
              setState(() => _camOn = !_camOn);
              _manager.toggleVideo(_camOn);
            },
          ),
          const SizedBox(width: 18),
          _circleButton(
            icon: Icons.cameraswitch,
            color: Colors.white24,
            iconColor: Colors.white,
            onTap: () => _manager.switchCamera(),
          ),
        ],
        const SizedBox(width: 18),
        _circleButton(
          icon: Icons.call_end,
          color: AppColors.destructive,
          iconColor: Colors.white,
          onTap: _hangUp,
        ),
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required Color color,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 26),
      ),
    );
  }
}
