import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../providers/player_provider.dart';

class PlayerBottomSheets {
  static void showTracksSheet(BuildContext context) {
    final playerProvider = context.read<PlayerProvider>();
    final player = playerProvider.player;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final audioTracks = player.state.tracks.audio
                .where((t) => t.id != 'no')
                .toList();
            final subtitleTracks = player.state.tracks.subtitle
                .where((t) => t.id != 'no')
                .toList();

            return Padding(
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'المسارات الصوتية',
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (audioTracks.isEmpty)
                      const Text(
                        'المسار الصوتي الافتراضي',
                        style: TextStyle(color: AppTheme.textSecondary),
                      )
                    else
                      ...audioTracks.map((track) {
                        final selected = player.state.track.audio.id == track.id;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: selected
                                ? AppTheme.primaryColor
                                : AppTheme.textSecondary,
                          ),
                          title: Text(
                            track.title ?? track.language ?? 'مسار صوتي ${track.id}',
                            style: const TextStyle(color: Colors.white),
                          ),
                          onTap: () async {
                            await player.setAudioTrack(track);
                            setModalState(() {});
                          },
                        );
                      }),
                    const Divider(color: Colors.white12, height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'الترجمة (Subtitles)',
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final result = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['srt', 'ass', 'vtt', 'sub'],
                            );
                            if (result != null && result.files.single.path != null) {
                              await playerProvider.setExternalSubtitle(
                                result.files.single.path!,
                              );
                              setModalState(() {});
                            }
                          },
                          icon: const Icon(Icons.folder_open, size: 18),
                          label: const Text('إضافة ملف ترجمة'),
                        ),
                      ],
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        player.state.track.subtitle.id == 'no'
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: player.state.track.subtitle.id == 'no'
                            ? AppTheme.primaryColor
                            : AppTheme.textSecondary,
                      ),
                      title: const Text(
                        'إيقاف الترجمة',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () async {
                        await player.setSubtitleTrack(SubtitleTrack.no());
                        setModalState(() {});
                      },
                    ),
                    ...subtitleTracks.map((track) {
                      final selected = player.state.track.subtitle.id == track.id;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: selected
                              ? AppTheme.primaryColor
                              : AppTheme.textSecondary,
                        ),
                        title: Text(
                          track.title ?? track.language ?? 'ترجمة ${track.id}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        onTap: () async {
                          await player.setSubtitleTrack(track);
                          setModalState(() {});
                        },
                      );
                    }),
                    const SizedBox(height: 10),
                    Text(
                      'حجم خط الترجمة: ${playerProvider.subtitleFontSize.toInt()}',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    Slider(
                      value: playerProvider.subtitleFontSize,
                      min: 20,
                      max: 64,
                      onChanged: (val) async {
                        await playerProvider.updateSubtitleFontSize(val);
                        setModalState(() {});
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static void showSpeedSheet(BuildContext context) {
    final player = context.read<PlayerProvider>().player;
    const speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'سرعة التشغيل',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: speeds.map((speed) {
                  final isSelected = (player.state.rate - speed).abs() < 0.01;
                  return ChoiceChip(
                    label: Text('${speed}x'),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryColor,
                    backgroundColor: AppTheme.cardDark,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) async {
                      await player.setRate(speed);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  static void showSleepTimerSheet(BuildContext context) {
    final provider = context.read<PlayerProvider>();
    final options = [15, 30, 45, 60, 90];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'مؤقت النوم التلقائي',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              if (provider.sleepRemaining != null)
                ListTile(
                  leading: const Icon(Icons.timer_off, color: Colors.redAccent),
                  title: Text(
                    'إلغاء المؤقت الحالي (${Formatters.formatDuration(provider.sleepRemaining!)})',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    provider.setSleepTimer(null);
                    Navigator.pop(ctx);
                  },
                ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: options.map((mins) {
                  return ActionChip(
                    backgroundColor: AppTheme.cardDark,
                    label: Text(
                      '$mins دقيقة',
                      style: const TextStyle(color: Colors.white),
                    ),
                    onPressed: () {
                      provider.setSleepTimer(Duration(minutes: mins));
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}
