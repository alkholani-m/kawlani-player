import 'package:audio_service/audio_service.dart';
import 'package:media_kit/media_kit.dart';
import '../models/video_item.dart';

late KawlaniAudioHandler globalAudioHandler;

Future<void> initAudioService(Player player) async {
  globalAudioHandler = await AudioService.init(
    builder: () => KawlaniAudioHandler(player),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.kawlani.kawlani_player.channel.audio',
      androidNotificationChannelName: 'Kawlani Player',
      androidNotificationChannelDescription: 'تشغيل الصوت في الخلفية - Kawlani Player',
      androidNotificationIcon: 'mipmap/ic_launcher',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
}

class KawlaniAudioHandler extends BaseAudioHandler with SeekHandler {
  final Player player;
  bool isBackgroundAudioActive = false;

  KawlaniAudioHandler(this.player) {
    _listenToPlayerState();
  }

  void _listenToPlayerState() {
    player.stream.playing.listen((isPlaying) {
      if (!isBackgroundAudioActive) return;
      _broadcastState(isPlaying: isPlaying);
    });

    player.stream.position.listen((position) {
      if (!isBackgroundAudioActive) return;
      _broadcastState(position: position);
    });

    player.stream.duration.listen((duration) {
      final current = mediaItem.value;
      if (current != null && duration > Duration.zero) {
        mediaItem.add(current.copyWith(duration: duration));
      }
    });
  }

  void activateBackgroundNotification(VideoItem video, Duration currentPos, Duration totalDur) {
    isBackgroundAudioActive = true;
    mediaItem.add(
      MediaItem(
        id: video.path,
        album: video.folderName,
        title: video.title,
        artist: 'Kawlani Player',
        duration: totalDur > Duration.zero ? totalDur : video.duration,
      ),
    );
    _broadcastState(isPlaying: player.state.playing, position: currentPos);
  }

  Future<void> deactivateBackgroundNotification() async {
    isBackgroundAudioActive = false;
    await stop();
  }

  void _broadcastState({bool? isPlaying, Duration? position}) {
    final playing = isPlaying ?? player.state.playing;
    final pos = position ?? player.state.position;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.rewind,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: pos,
        speed: player.state.rate,
      ),
    );
  }

  @override
  Future<void> play() async {
    await player.play();
  }

  @override
  Future<void> pause() async {
    await player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
  }

  @override
  Future<void> fastForward() async {
    final target = player.state.position + const Duration(seconds: 10);
    final maxDur = player.state.duration;
    await player.seek(target > maxDur ? maxDur : target);
  }

  @override
  Future<void> rewind() async {
    final target = player.state.position - const Duration(seconds: 10);
    await player.seek(target < Duration.zero ? Duration.zero : target);
  }

  @override
  Future<void> stop() async {
    isBackgroundAudioActive = false;
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
    await super.stop();
  }
}
