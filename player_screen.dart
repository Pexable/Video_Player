import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:video_player/video_player.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/video_item.dart';
import '../services/video_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

enum AspectMode { fit, fill, stretch }

class PlayerScreen extends StatefulWidget {
  final List<VideoItem> playlist;
  final int initialIndex;

  const PlayerScreen({
    super.key,
    required this.playlist,
    required this.initialIndex,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late int _currentIndex;
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _showControls = true;
  bool _isLocked = false;
  bool _isLandscape = false;
  double _playbackSpeed = 1.0;
  AspectMode _aspectMode = AspectMode.fit;
  Timer? _hideTimer;

  // Gesture feedback states
  double _brightness = 0.5;
  double _volume = 0.5;
  String? _gestureFeedbackText;
  IconData? _gestureFeedbackIcon;
  Timer? _feedbackTimer;

  VideoItem get _currentVideo => widget.playlist[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initHardwareControls();
    _loadVideo(_currentIndex);
  }

  Future<void> _initHardwareControls() async {
    try {
      _brightness = await ScreenBrightness().application;
    } catch (_) {}
    try {
      VolumeController.instance.showSystemUI = false;
      _volume = await VolumeController.instance.getVolume();
    } catch (_) {}
  }

  Future<void> _loadVideo(int index) async {
    setState(() {
      _isInitialized = false;
      _currentIndex = index;
    });

    await _controller?.dispose();
    final File? file = await _currentVideo.getFile();
    if (file == null || !await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ভিডিও ফাইলটি খুঁজে পাওয়া যায়নি!')),
        );
      }
      return;
    }

    final controller = VideoPlayerController.file(file);
    _controller = controller;
    await controller.initialize();

    // Auto-orient landscape if video is wide
    if (controller.value.size.width > controller.value.size.height) {
      _setOrientation(true);
    }

    // Resume from last saved position
    final savedPosMs = await VideoStorageService.getPlaybackPosition(_currentVideo.id);
    if (savedPosMs > 2000 &&
        savedPosMs < controller.value.duration.inMilliseconds - 3000) {
      await controller.seekTo(Duration(milliseconds: savedPosMs));
    }

    await controller.setPlaybackSpeed(_playbackSpeed);
    await controller.play();

    controller.addListener(_videoListener);

    if (mounted) {
      setState(() => _isInitialized = true);
      _startHideTimer();
    }
  }

  void _videoListener() {
    if (!mounted || _controller == null) return;
    setState(() {});
    // Auto play next video when current finishes
    if (_controller!.value.position >= _controller!.value.duration &&
        _controller!.value.duration > Duration.zero &&
        !_controller!.value.isPlaying) {
      VideoStorageService.savePlaybackPosition(_currentVideo.id, 0);
      if (_currentIndex < widget.playlist.length - 1) {
        _loadVideo(_currentIndex + 1);
      }
    }
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _controller != null && _controller!.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _startHideTimer();
  }

  void _setOrientation(bool landscape) {
    _isLandscape = landscape;
    if (landscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _showGestureHUD(IconData icon, String text) {
    _feedbackTimer?.cancel();
    setState(() {
      _gestureFeedbackIcon = icon;
      _gestureFeedbackText = text;
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() {
          _gestureFeedbackIcon = null;
          _gestureFeedbackText = null;
        });
      }
    });
  }

  void _seekRelative(int seconds) {
    if (_controller == null || !_isInitialized) return;
    final current = _controller!.value.position;
    final total = _controller!.value.duration;
    var target = current + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (target > total) target = total;
    _controller!.seekTo(target);
    _showGestureHUD(
      seconds > 0 ? Icons.forward_10 : Icons.replay_10,
      '${seconds > 0 ? '+' : ''}${seconds}s',
    );
  }

  void _cycleSpeed() {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_playbackSpeed) + 1) % speeds.length;
    setState(() => _playbackSpeed = speeds[nextIdx]);
    _controller?.setPlaybackSpeed(_playbackSpeed);
    _startHideTimer();
  }

  void _cycleAspectMode() {
    setState(() {
      if (_aspectMode == AspectMode.fit) {
        _aspectMode = AspectMode.fill;
      } else if (_aspectMode == AspectMode.fill) {
        _aspectMode = AspectMode.stretch;
      } else {
        _aspectMode = AspectMode.fit;
      }
    });
    _showGestureHUD(
      Icons.aspect_ratio,
      _aspectMode == AspectMode.fit
          ? 'Fit to Screen'
          : _aspectMode == AspectMode.fill
              ? 'Zoom / Crop'
              : 'Stretch',
    );
    _startHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    if (_controller != null && _isInitialized) {
      VideoStorageService.savePlaybackPosition(
        _currentVideo.id,
        _controller!.value.position.inMilliseconds,
      );
    }
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  Widget _buildVideoSurface() {
    if (!_isInitialized || _controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    }

    final size = _controller!.value.size;
    if (_aspectMode == AspectMode.stretch) {
      return SizedBox.expand(child: VideoPlayer(_controller!));
    } else if (_aspectMode == AspectMode.fill) {
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(_controller!),
          ),
        ),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _controller!.value.aspectRatio,
        child: VideoPlayer(_controller!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final position = _controller?.value.position ?? Duration.zero;
    final duration = _controller?.value.duration ?? Duration.zero;
    final isPlaying = _controller?.value.isPlaying ?? false;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        onDoubleTapDown: (details) {
          if (_isLocked) return;
          if (details.globalPosition.dx < screenWidth / 2) {
            _seekRelative(-10);
          } else {
            _seekRelative(10);
          }
        },
        onVerticalDragUpdate: (details) async {
          if (_isLocked) return;
          final delta = -details.delta.dy / 250;
          if (details.globalPosition.dx < screenWidth / 2) {
            // Left side: Brightness
            _brightness = (_brightness + delta).clamp(0.01, 1.0);
            try {
              await ScreenBrightness().setApplicationScreenBrightness(_brightness);
            } catch (_) {}
            _showGestureHUD(
              Icons.brightness_6,
              'Brightness ${(_brightness * 100).round()}%',
            );
          } else {
            // Right side: Volume
            _volume = (_volume + delta).clamp(0.0, 1.0);
            try {
              await VolumeController.instance.setVolume(_volume);
            } catch (_) {}
            _showGestureHUD(
              _volume == 0 ? Icons.volume_off : Icons.volume_up,
              'Volume ${(_volume * 100).round()}%',
            );
          }
        },
        child: Stack(
          children: [
            // Video Layer
            Positioned.fill(child: _buildVideoSurface()),

            // Center Gesture HUD (Brightness / Volume / Seek)
            if (_gestureFeedbackText != null)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.72),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_gestureFeedbackIcon, color: AppTheme.primaryColor, size: 36),
                      const SizedBox(height: 8),
                      Text(
                        _gestureFeedbackText!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Lock Button when Locked
            if (_isLocked && _showControls)
              Positioned(
                top: 32,
                left: 24,
                child: SafeArea(
                  child: FloatingActionButton.small(
                    backgroundColor: Colors.black54,
                    onPressed: () {
                      setState(() => _isLocked = false);
                      _startHideTimer();
                    },
                    child: const Icon(Icons.lock, color: AppTheme.primaryColor),
                  ),
                ),
              ),

            // Full Player Controls Overlay
            if (!_isLocked && _showControls)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.75),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withOpacity(0.85),
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Top Bar
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_back, color: Colors.white),
                                onPressed: () => Navigator.pop(context),
                              ),
                              Expanded(
                                child: Text(
                                  _currentVideo.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              // Speed Chip
                              TextButton(
                                onPressed: _cycleSpeed,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white12,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${_playbackSpeed}x',
                                    style: const TextStyle(
                                      color: AppTheme.primaryColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.screen_rotation, color: Colors.white),
                                onPressed: () => _setOrientation(!_isLandscape),
                              ),
                            ],
                          ),
                        ),

                        // Bottom Bar (Seekbar & Playback Buttons)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Text(
                                    Formatters.formatDuration(position),
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                  Expanded(
                                    child: Slider(
                                      activeColor: AppTheme.primaryColor,
                                      inactiveColor: Colors.white24,
                                      value: duration.inMilliseconds > 0
                                          ? position.inMilliseconds
                                              .clamp(0, duration.inMilliseconds)
                                              .toDouble()
                                          : 0.0,
                                      max: duration.inMilliseconds > 0
                                          ? duration.inMilliseconds.toDouble()
                                          : 1.0,
                                      onChanged: (val) {
                                        _controller?.seekTo(Duration(milliseconds: val.toInt()));
                                        _startHideTimer();
                                      },
                                    ),
                                  ),
                                  Text(
                                    Formatters.formatDuration(duration),
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.lock_open, color: Colors.white),
                                    onPressed: () => setState(() => _isLocked = true),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.skip_previous, color: Colors.white, size: 30),
                                    onPressed: _currentIndex > 0
                                        ? () => _loadVideo(_currentIndex - 1)
                                        : null,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.replay_10, color: Colors.white, size: 28),
                                    onPressed: () => _seekRelative(-10),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      if (isPlaying) {
                                        _controller?.pause();
                                      } else {
                                        _controller?.play();
                                      }
                                      _startHideTimer();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: const BoxDecoration(
                                        color: AppTheme.primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isPlaying ? Icons.pause : Icons.play_arrow,
                                        color: Colors.black,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.forward_10, color: Colors.white, size: 28),
                                    onPressed: () => _seekRelative(10),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.skip_next, color: Colors.white, size: 30),
                                    onPressed: _currentIndex < widget.playlist.length - 1
                                        ? () => _loadVideo(_currentIndex + 1)
                                        : null,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.aspect_ratio, color: Colors.white),
                                    onPressed: _cycleAspectMode,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
