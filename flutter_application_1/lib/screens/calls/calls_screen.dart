// lib/screens/calls/call_screen.dart

import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

// 🌟 మీ కాన్ఫిగరేషన్ ఫైల్ పాత్ కరెక్ట్ గా ఉందో లేదో చూసుకోండి
import '../../config/agora_config.dart';

class CallScreen extends StatefulWidget {
  final String channelId;
  final bool isVideoCall;
  final String targetName;
  final String targetProfilePic;

  const CallScreen({
    super.key,
    required this.channelId,
    required this.isVideoCall,
    required this.targetName,
    this.targetProfilePic = '',
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with TickerProviderStateMixin {
  int? _remoteUid;
  bool _localUserJoined = false;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  late RtcEngine _engine;

  Timer? _timer;
  int _secondsElapsed = 0;

  Offset _pipPosition = const Offset(20, 60);
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _isSpeakerOn = widget.isVideoCall; // వీడియో అయితే డీఫాల్ట్ స్పీకర్ ఆన్

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    initAgora();
  }

  Future<void> initAgora() async {
    try {
      // 1. పర్మిషన్స్ అడగడం
      await [Permission.microphone, Permission.camera].request();

      // 2. ఇంజిన్ క్రియేట్ చేయడం
      _engine = createAgoraRtcEngine();
      await _engine.initialize(
        RtcEngineContext(
          appId: AgoraConfig.appId,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );

      // 3. ఈవెంట్స్ హ్యాండిల్ చేయడం
      _engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            debugPrint("🌟 Local user ${connection.localUid} joined");

            // 🌟 THE FIX: కాల్ కనెక్ట్ అయ్యాకే స్పీకర్ సెట్ చేయాలి (క్రాష్ అవ్వదు)
            _engine.setEnableSpeakerphone(_isSpeakerOn);

            if (mounted) setState(() => _localUserJoined = true);
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            debugPrint("🌟 Remote user $remoteUid joined");
            if (mounted) {
              setState(() {
                _remoteUid = remoteUid;
                _pulseController.stop();
              });
              _startTimer();
            }
          },
          onUserOffline:
              (
                RtcConnection connection,
                int remoteUid,
                UserOfflineReasonType reason,
              ) {
                debugPrint("🌟 Remote user $remoteUid left channel");
                if (mounted) setState(() => _remoteUid = null);
                _endCall();
              },
        ),
      );

      // 4. వీడియో/ఆడియో మోడ్ సెట్ చేయడం
      if (widget.isVideoCall) {
        await _engine.enableVideo();
        await _engine.startPreview();
      } else {
        await _engine.enableAudio();
      }

      String? token;
      if (AgoraConfig.isSecureMode) {
        // Prod లో ఉంటే ఇక్కడ టోకెన్ తెచ్చుకునే లాజిక్ రాయొచ్చు
      }

      // 5. ఛానెల్ లో జాయిన్ అవ్వడం
      await _engine.joinChannel(
        token: token ?? '',
        channelId: widget.channelId,
        uid: 0,
        options: const ChannelMediaOptions(
          // ఆటోమేటిక్ గా ఆడియో పబ్లిష్ అవ్వడానికి
          publishMicrophoneTrack: true,
          publishCameraTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
    } catch (e) {
      debugPrint("🔥 Agora Error: $e");
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _secondsElapsed++);

        // 🌟 THE FIX 2: అవతలి వాళ్ళు ఇంకా జాయిన్ అవ్వలేదు (remoteUid == null)
        // మరియు 60 సెకన్లు దాటిపోయాయి.. వెంటనే కాల్ ఎండ్ చేసేయాలి!
        if (_remoteUid == null && _secondsElapsed >= 60) {
          _endCall();
        }
      }
    });
  }

  String _formattedTime() {
    int minutes = _secondsElapsed ~/ 60;
    int seconds = _secondsElapsed % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _disposeAgora();
    super.dispose();
  }

  Future<void> _disposeAgora() async {
    try {
      await _engine.leaveChannel();
      await _engine.release();
    } catch (e) {
      debugPrint("🔥 Error disposing Agora: $e");
    }
  }

  void _onToggleMute() {
    setState(() => _isMuted = !_isMuted);
    _engine.muteLocalAudioStream(_isMuted);
  }

  void _onToggleCamera() {
    if (!widget.isVideoCall) return;
    setState(() => _isCameraOff = !_isCameraOff);
    _engine.muteLocalVideoStream(_isCameraOff);
  }

  void _onSwitchCamera() {
    if (!widget.isVideoCall) return;
    _engine.switchCamera();
  }

  void _onToggleSpeaker() {
    setState(() => _isSpeakerOn = !_isSpeakerOn);
    _engine.setEnableSpeakerphone(_isSpeakerOn);
  }

  void _endCall() {
    _timer?.cancel();
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          SizedBox.expand(
            child: widget.isVideoCall ? _videoView() : _audioView(),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.targetName,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _remoteUid != null ? _formattedTime() : "Calling...",
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        icon: _isSpeakerOn
                            ? CupertinoIcons.speaker_3_fill
                            : CupertinoIcons.speaker_slash_fill,
                        isActive: _isSpeakerOn,
                        onTap: _onToggleSpeaker,
                      ),
                      if (widget.isVideoCall)
                        _buildControlButton(
                          icon: _isCameraOff
                              ? CupertinoIcons.video_camera_solid
                              : CupertinoIcons.video_camera,
                          isActive: !_isCameraOff,
                          activeColor: Colors.white24,
                          inactiveColor: Colors.white.withValues(alpha: 0.4),
                          onTap: _onToggleCamera,
                        ),
                      _buildControlButton(
                        icon: _isMuted
                            ? CupertinoIcons.mic_slash_fill
                            : CupertinoIcons.mic_fill,
                        isActive: !_isMuted,
                        activeColor: Colors.white24,
                        inactiveColor: Colors.white.withValues(alpha: 0.4),
                        onTap: _onToggleMute,
                      ),
                      GestureDetector(
                        onTap: _endCall,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.phone_down_fill,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    Color activeColor = Colors.white24,
    Color inactiveColor = Colors.white54,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isActive ? activeColor : inactiveColor,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }

  Widget _videoView() {
    return Stack(
      children: [
        SizedBox.expand(
          child: _remoteUid != null
              ? AgoraVideoView(
                  controller: VideoViewController.remote(
                    rtcEngine: _engine,
                    canvas: VideoCanvas(uid: _remoteUid),
                    connection: RtcConnection(channelId: widget.channelId),
                  ),
                )
              : Container(color: Colors.grey.shade900),
        ),
        if (_localUserJoined && !_isCameraOff)
          Positioned(
            top: _pipPosition.dy,
            right: _pipPosition.dx,
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() {
                  _pipPosition = Offset(
                    (_pipPosition.dx - details.delta.dx).clamp(
                      10.0,
                      MediaQuery.of(context).size.width - 120,
                    ),
                    (_pipPosition.dy + details.delta.dy).clamp(
                      10.0,
                      MediaQuery.of(context).size.height - 250,
                    ),
                  );
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 100),
                width: 110,
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      AgoraVideoView(
                        controller: VideoViewController(
                          rtcEngine: _engine,
                          canvas: const VideoCanvas(uid: 0),
                        ),
                      ),
                      Positioned(
                        bottom: 5,
                        right: 5,
                        child: GestureDetector(
                          onTap: _onSwitchCamera,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.switch_camera,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _audioView() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blueGrey.shade900, Colors.black],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              if (_remoteUid == null)
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    return Container(
                      width: 140 + (_pulseController.value * 100),
                      height: 140 + (_pulseController.value * 100),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.blueAccent.withValues(
                          alpha: (1.0 - _pulseController.value) * 0.3,
                        ),
                      ),
                    );
                  },
                ),
              CircleAvatar(
                radius: 70,
                backgroundColor: Colors.grey.shade800,
                backgroundImage: widget.targetProfilePic.isNotEmpty
                    ? CachedNetworkImageProvider(widget.targetProfilePic)
                    : const CachedNetworkImageProvider(
                        'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                      ),
                child: widget.targetProfilePic.isEmpty
                    ? const Icon(
                        CupertinoIcons.person_fill,
                        size: 60,
                        color: Colors.white54,
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}
