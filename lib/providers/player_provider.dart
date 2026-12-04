import 'dart:async';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/video_item.dart';
import '../services/audio_handler_service.dart';
import '../services/storage_service.dart';

enum VideoAspectFit { contain, cover, fill }

enum RepeatModeOption { none, single, all }

class PlayerProvider extends ChangeNotifier {
  final StorageService storageService;
  late final Player player;
  late final VideoController videoController;

  List<VideoItem> _playlist = [];
  int _currentIndex = 0;
  bool _isLocked = false;
  bool _isBackgroundAudio = false;
  VideoAspectFit _aspectFit = VideoAspectFit.contain;
  RepeatModeOption _repeatMode = RepeatModeOption.none;
  double _subtitleFontSize = 38.0;
  Timer? _sleepTimer;
  Duration? _sleepRemaining;

  StreamSubscription? _completedSub;
  StreamSubscription? _positionSub;

  PlayerProvider({required this.storageService}) {
    player = Player(
      configuration: const PlayerConfiguration(
        title: 'Kawlani Player',
        bufferSize: 32 * 1024 * 1024,
      ),
    );
    videoController = VideoController(player);
    _subtitleFontSize = storageService.getSubtitleFontSize();
    _initListeners();
  }

  VideoItem? get currentVideo =>
      (_playlist.isNotEmpty && _currentIndex >= 0 && _currentIndex < _playlist.length)
          ? _playlist[_currentIndex]
          : null;

  List<VideoItem> get playlist => _playlist;
  int get currentIndex => _currentIndex;
  bool get isLocked => _isLocked;
  bool get isBackgroundAudio => _isBackgroundAudio;
  VideoAspectFit get aspectFit => _aspectFit;
  RepeatModeOption get repeatMode => _repeatMode;
  double get subtitleFontSize => _subtitleFontSize;
  Duration? get sleepRemaining => _sleepRemaining;

  BoxFit get boxFit {
    switch (_aspectFit) {
      case VideoAspectFit.contain:
        return BoxFit.contain;
      case VideoAspectFit.cover:
        return BoxFit.cover;
      case VideoAspectFit.fill:
        return BoxFit.fill;
    }
  }

  String get aspectFitLabel {
    switch (_aspectFit) {
      case VideoAspectFit.contain:
        return 'ملائم';
      case VideoAspectFit.cover:
        return 'تكبير';
      case VideoAspectFit.fill:
        return 'ملء الشاشة';
    }
  }

  void _initListeners() {
    _completedSub = player.stream.completed.listen((completed) {
      if (completed) {
        _handleVideoCompleted();
      }
    });

    int lastSavedSec = 0;
    _positionSub = player.stream.position.listen((pos) {
      final video = currentVideo;
      if (video != null && !video.isNetwork) {
        if ((pos.inSeconds - lastSavedSec).abs() >= 4) {
          lastSavedSec = pos.inSeconds;
          storageService.saveVideoProgress(
            video.id,
            pos.inMilliseconds,
            player.state.duration.inMilliseconds,
          );
        }
      }
    });
  }

  Future<void> _handleVideoCompleted() async {
    if (_repeatMode == RepeatModeOption.single) {
      await player.seek(Duration.zero);
      await player.play();
    } else if (_repeatMode == RepeatModeOption.all) {
      if (_currentIndex + 1 < _playlist.length) {
        await playAtIndex(_currentIndex + 1);
      } else if (_playlist.isNotEmpty) {
        await playAtIndex(0);
      }
    } else {
      if (_currentIndex + 1 < _playlist.length) {
        await playAtIndex(_currentIndex + 1);
      }
    }
  }

  Future<void> openPlaylist(List<VideoItem> items, int startIndex) async {
    _playlist = items;
    _currentIndex = startIndex;
    await _playCurrent();
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _playlist.length) return;
    _currentIndex = index;
    await _playCurrent();
  }

  Future<void> _playCurrent() async {
    final video = currentVideo;
    if (video == null) return;

    await WakelockPlus.enable();
    await player.open(Media(video.path), play: true);

    if (!video.isNetwork) {
      await storageService.addToRecent(video.id);
      final savedMs = storageService.getVideoProgress(video.id);
      if (savedMs > 2000) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (player.state.duration.inMilliseconds > savedMs) {
            player.seek(Duration(milliseconds: savedMs));
          }
        });
      }
    }

    if (_isBackgroundAudio) {
      globalAudioHandler.activateBackgroundNotification(
        video,
        Duration.zero,
        video.duration,
      );
    }

    notifyListeners();
  }

  Future<void> playNext() async {
    if (_currentIndex + 1 < _playlist.length) {
      await playAtIndex(_currentIndex + 1);
    }
  }

  Future<void> playPrevious() async {
    if (player.state.position.inSeconds > 4) {
      await player.seek(Duration.zero);
    } else if (_currentIndex - 1 >= 0) {
      await playAtIndex(_currentIndex - 1);
    } else {
      await player.seek(Duration.zero);
    }
  }

  void toggleLock() {
    _isLocked = !_isLocked;
    notifyListeners();
  }

  void cycleAspectFit() {
    switch (_aspectFit) {
      case VideoAspectFit.contain:
        _aspectFit = VideoAspectFit.cover;
        break;
      case VideoAspectFit.cover:
        _aspectFit = VideoAspectFit.fill;
        break;
      case VideoAspectFit.fill:
        _aspectFit = VideoAspectFit.contain;
        break;
    }
    notifyListeners();
  }

  void cycleRepeatMode() {
    switch (_repeatMode) {
      case RepeatModeOption.none:
        _repeatMode = RepeatModeOption.single;
        player.setPlaylistMode(PlaylistMode.single);
        break;
      case RepeatModeOption.single:
        _repeatMode = RepeatModeOption.all;
        player.setPlaylistMode(PlaylistMode.none);
        break;
      case RepeatModeOption.all:
        _repeatMode = RepeatModeOption.none;
        player.setPlaylistMode(PlaylistMode.none);
        break;
    }
    notifyListeners();
  }

  Future<void> enableBackgroundAudioMode() async {
    final video = currentVideo;
    if (video == null) return;
    _isBackgroundAudio = true;
    globalAudioHandler.activateBackgroundNotification(
      video,
      player.state.position,
      player.state.duration,
    );
    notifyListeners();
  }

  Future<void> disableBackgroundAudioMode() async {
    _isBackgroundAudio = false;
    await globalAudioHandler.deactivateBackgroundNotification();
    notifyListeners();
  }

  Future<void> setExternalSubtitle(String filePath) async {
    await player.setSubtitleTrack(SubtitleTrack.uri(filePath));
    notifyListeners();
  }

  Future<void> updateSubtitleFontSize(double size) async {
    _subtitleFontSize = size;
    await storageService.setSubtitleFontSize(size);
    notifyListeners();
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    _sleepRemaining = duration;
    if (duration == null) {
      notifyListeners();
      return;
    }

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepRemaining == null) {
        timer.cancel();
        return;
      }
      if (_sleepRemaining!.inSeconds <= 1) {
        timer.cancel();
        _sleepRemaining = null;
        player.pause();
        notifyListeners();
      } else {
        _sleepRemaining = _sleepRemaining! - const Duration(seconds: 1);
        notifyListeners();
      }
    });
    notifyListeners();
  }

  Future<void> stopPlaybackAndCleanup() async {
    final video = currentVideo;
    if (video != null && !video.isNetwork) {
      await storageService.saveVideoProgress(
        video.id,
        player.state.position.inMilliseconds,
        player.state.duration.inMilliseconds,
      );
    }
    _sleepTimer?.cancel();
    _sleepRemaining = null;
    _isBackgroundAudio = false;
    await globalAudioHandler.deactivateBackgroundNotification();
    await player.stop();
    await WakelockPlus.disable();
    notifyListeners();
  }

  @override
  void dispose() {
    _completedSub?.cancel();
    _positionSub?.cancel();
    _sleepTimer?.cancel();
    player.dispose();
    super.dispose();
  }
}
