import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../providers/player_provider.dart';
import '../widgets/player_bottom_sheets.dart';

class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _pipChannel =
      MethodChannel('com.kawlani.kawlani_player/pip');

  bool _showControls = true;
  Timer? _hideControlsTimer;

  // متغيرات إيماءات السحب
  double _currentVolume = 0.5;
  double _currentBrightness = 0.5;
  String? _gestureIndicatorText;
  IconData? _gestureIndicatorIcon;
  double? _gestureIndicatorValue;

  // متغيرات السحب الأفقي للتقديم والتأخير
  Duration? _dragSeekTarget;
  Duration _dragStartPosition = Duration.zero;
  double _horizontalDragAccum = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterFullScreen();
    _initHardwareControls();
    _startHideControlsTimer();
  }

  Future<void> _enterFullScreen() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _exitFullScreen() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _initHardwareControls() async {
    try {
      VolumeController.instance.showSystemUI = false;
      _currentVolume = await VolumeController.instance.getVolume();
    } catch (_) {}

    try {
      _currentBrightness = await ScreenBrightness.instance.application;
    } catch (_) {}
  }

  void _startHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _showControls) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startHideControlsTimer();
    }
  }

  void _showGestureHUD({
    required IconData icon,
    required String text,
    double? value,
  }) {
    setState(() {
      _gestureIndicatorIcon = icon;
      _gestureIndicatorText = text;
      _gestureIndicatorValue = value;
    });
  }

  void _hideGestureHUD() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          _gestureIndicatorText = null;
          _gestureIndicatorIcon = null;
          _gestureIndicatorValue = null;
        });
      }
    });
  }

  Future<void> _enablePiP() async {
    try {
      final isAvailable =
          await _pipChannel.invokeMethod<bool>('isPipAvailable') ?? false;
      if (isAvailable) {
        setState(() => _showControls = false);
        await _pipChannel.invokeMethod('enterPip');
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('وضع صورة داخل صورة غير مدعوم على هذا الجهاز'),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _switchToBackgroundAudio() async {
    final provider = context.read<PlayerProvider>();
    await provider.enableBackgroundAudioMode();
    if (!mounted) return;
    await _exitFullScreen();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _handleBackNavigation() async {
    final provider = context.read<PlayerProvider>();
    if (!provider.isBackgroundAudio) {
      await provider.stopPlaybackAndCleanup();
    }
    await _exitFullScreen();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideControlsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerProvider = context.watch<PlayerProvider>();
    final player = playerProvider.player;
    final video = playerProvider.currentVideo;
    final screenSize = MediaQuery.of(context).size;
    final isInPipWindow = screenSize.width < 320 || screenSize.height < 260;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) {
          await _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. طبقة عرض الفيديو الأساسية
            Center(
              child: Video(
                controller: playerProvider.videoController,
                fit: isInPipWindow ? BoxFit.contain : playerProvider.boxFit,
                controls: NoVideoControls,
                subtitleViewConfiguration: SubtitleViewConfiguration(
                  style: TextStyle(
                    height: 1.4,
                    fontSize: playerProvider.subtitleFontSize,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    backgroundColor: Colors.black54,
                  ),
                  padding: const EdgeInsets.all(24.0),
                ),
              ),
            ),

            // 2. طبقة الإيماءات باللمس
            if (!playerProvider.isLocked && !isInPipWindow)
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleControls,
                onDoubleTapDown: (details) async {
                  final screenWidth = MediaQuery.of(context).size.width;
                  final dx = details.globalPosition.dx;
                  if (dx < screenWidth * 0.35) {
                    final target =
                        player.state.position - const Duration(seconds: 10);
                    await player.seek(
                      target < Duration.zero ? Duration.zero : target,
                    );
                    _showGestureHUD(
                      icon: Icons.replay_10_rounded,
                      text: '-10 ثواني',
                    );
                    _hideGestureHUD();
                  } else if (dx > screenWidth * 0.65) {
                    final target =
                        player.state.position + const Duration(seconds: 10);
                    final maxDur = player.state.duration;
                    await player.seek(target > maxDur ? maxDur : target);
                    _showGestureHUD(
                      icon: Icons.forward_10_rounded,
                      text: '+10 ثواني',
                    );
                    _hideGestureHUD();
                  } else {
                    await player.playOrPause();
                  }
                },
                onVerticalDragUpdate: (details) async {
                  final screenWidth = MediaQuery.of(context).size.width;
                  final screenHeight = MediaQuery.of(context).size.height;
                  final delta = -details.delta.dy / (screenHeight * 0.7);

                  if (details.globalPosition.dx < screenWidth / 2) {
                    _currentBrightness =
                        (_currentBrightness + delta).clamp(0.01, 1.0);
                    try {
                      await ScreenBrightness.instance
                          .setApplicationScreenBrightness(_currentBrightness);
                    } catch (_) {}
                    _showGestureHUD(
                      icon: Icons.brightness_6_rounded,
                      text: '${(_currentBrightness * 100).round()}%',
                      value: _currentBrightness,
                    );
                  } else {
                    _currentVolume = (_currentVolume + delta).clamp(0.0, 1.0);
                    try {
                      await VolumeController.instance.setVolume(_currentVolume);
                    } catch (_) {}
                    _showGestureHUD(
                      icon: _currentVolume == 0
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      text: '${(_currentVolume * 100).round()}%',
                      value: _currentVolume,
                    );
                  }
                },
                onVerticalDragEnd: (_) => _hideGestureHUD(),
                onHorizontalDragStart: (_) {
                  _dragStartPosition = player.state.position;
                  _horizontalDragAccum = 0.0;
                },
                onHorizontalDragUpdate: (details) {
                  final screenWidth = MediaQuery.of(context).size.width;
                  _horizontalDragAccum += details.delta.dx;
                  final offsetSeconds =
                      ((_horizontalDragAccum / screenWidth) * 90).round();
                  var target =
                      _dragStartPosition + Duration(seconds: offsetSeconds);
                  if (target < Duration.zero) target = Duration.zero;
                  if (target > player.state.duration) {
                    target = player.state.duration;
                  }
                  _dragSeekTarget = target;
                  _showGestureHUD(
                    icon: offsetSeconds >= 0
                        ? Icons.fast_forward_rounded
                        : Icons.fast_rewind_rounded,
                    text:
                        '${Formatters.formatDuration(target)} / ${Formatters.formatDuration(player.state.duration)}',
                  );
                },
                onHorizontalDragEnd: (_) async {
                  if (_dragSeekTarget != null) {
                    await player.seek(_dragSeekTarget!);
                    _dragSeekTarget = null;
                  }
                  _hideGestureHUD();
                },
              ),

            // 3. مؤشر الإيماءات الوسطي
            if (_gestureIndicatorText != null && !isInPipWindow)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _gestureIndicatorIcon,
                        color: AppTheme.primaryColor,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _gestureIndicatorText!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_gestureIndicatorValue != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: 110,
                          child: LinearProgressIndicator(
                            value: _gestureIndicatorValue,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // 4. زر فتح القفل
            if (playerProvider.isLocked && !isInPipWindow)
              Positioned(
                top: 32,
                left: 24,
                child: SafeArea(
                  child: FloatingActionButton.small(
                    backgroundColor: Colors.black.withValues(alpha: 0.7),
                    foregroundColor: AppTheme.primaryColor,
                    onPressed: playerProvider.toggleLock,
                    child: const Icon(Icons.lock_rounded),
                  ),
                ),
              ),

            // 5. أزرار التحكم العلوية والسفلية
            if (_showControls && !playerProvider.isLocked && !isInPipWindow) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _handleBackNavigation,
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: Colors.white),
                        ),
                        Expanded(
                          child: Text(
                            video?.title ?? 'Kawlani Player',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تشغيل في الخلفية كصوت',
                          onPressed: _switchToBackgroundAudio,
                          icon: const Icon(Icons.headphones_rounded,
                              color: AppTheme.primaryColor),
                        ),
                        IconButton(
                          tooltip: 'صورة داخل صورة (PiP)',
                          onPressed: _enablePiP,
                          icon: const Icon(Icons.picture_in_picture_alt_rounded,
                              color: Colors.white),
                        ),
                        IconButton(
                          tooltip: 'الترجمة والصوت',
                          onPressed: () {
                            _hideControlsTimer?.cancel();
                            PlayerBottomSheets.showTracksSheet(context);
                          },
                          icon: const Icon(Icons.subtitles_rounded,
                              color: Colors.white),
                        ),
                        IconButton(
                          tooltip: 'مؤقت النوم',
                          onPressed: () {
                            _hideControlsTimer?.cancel();
                            PlayerBottomSheets.showSleepTimerSheet(context);
                          },
                          icon: Icon(
                            Icons.bedtime_rounded,
                            color: playerProvider.sleepRemaining != null
                                ? AppTheme.primaryColor
                                : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.9),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StreamBuilder<Duration>(
                          stream: player.stream.position,
                          builder: (context, posSnapshot) {
                            final position =
                                posSnapshot.data ?? player.state.position;
                            final duration = player.state.duration;
                            final maxMs = duration.inMilliseconds > 0
                                ? duration.inMilliseconds.toDouble()
                                : 1.0;
                            final valMs = position.inMilliseconds
                                .clamp(0, duration.inMilliseconds)
                                .toDouble();

                            return Row(
                              children: [
                                Text(
                                  Formatters.formatDuration(position),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: valMs,
                                    min: 0.0,
                                    max: maxMs,
                                    onChanged: (v) {
                                      _startHideControlsTimer();
                                      player.seek(
                                        Duration(milliseconds: v.toInt()),
                                      );
                                    },
                                  ),
                                ),
                                Text(
                                  Formatters.formatDuration(duration),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'قفل الشاشة',
                              onPressed: playerProvider.toggleLock,
                              icon: const Icon(Icons.lock_open_rounded,
                                  color: Colors.white),
                            ),
                            IconButton(
                              tooltip: 'وضع التكرار',
                              onPressed: () {
                                _startHideControlsTimer();
                                playerProvider.cycleRepeatMode();
                              },
                              icon: Icon(
                                playerProvider.repeatMode ==
                                        RepeatModeOption.single
                                    ? Icons.repeat_one_rounded
                                    : Icons.repeat_rounded,
                                color: playerProvider.repeatMode !=
                                        RepeatModeOption.none
                                    ? AppTheme.primaryColor
                                    : Colors.white,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                _startHideControlsTimer();
                                playerProvider.playPrevious();
                              },
                              icon: const Icon(Icons.skip_previous_rounded,
                                  color: Colors.white, size: 30),
                            ),
                            StreamBuilder<bool>(
                              stream: player.stream.playing,
                              builder: (context, snapshot) {
                                final isPlaying =
                                    snapshot.data ?? player.state.playing;
                                return Container(
                                  decoration: const BoxDecoration(
                                    color: AppTheme.primaryColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    onPressed: () {
                                      _startHideControlsTimer();
                                      player.playOrPause();
                                    },
                                    icon: Icon(
                                      isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.black,
                                      size: 34,
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              onPressed: () {
                                _startHideControlsTimer();
                                playerProvider.playNext();
                              },
                              icon: const Icon(Icons.skip_next_rounded,
                                  color: Colors.white, size: 30),
                            ),
                            TextButton(
                              onPressed: () {
                                _hideControlsTimer?.cancel();
                                PlayerBottomSheets.showSpeedSheet(context);
                              },
                              child: Text(
                                '${player.state.rate}x',
                                style: const TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: playerProvider.aspectFitLabel,
                              onPressed: () {
                                _startHideControlsTimer();
                                playerProvider.cycleAspectFit();
                              },
                              icon: const Icon(Icons.aspect_ratio_rounded,
                                  color: Colors.white),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}