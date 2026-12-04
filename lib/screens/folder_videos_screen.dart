import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../models/video_item.dart';
import '../providers/media_library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/video_tile.dart';
import 'video_player_screen.dart';

class FolderVideosScreen extends StatelessWidget {
  final VideoFolder folder;

  const FolderVideosScreen({super.key, required this.folder});

  @override
  Widget build(BuildContext context) {
    final library = context.watch<MediaLibraryProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(folder.name),
      ),
      body: FutureBuilder<List<VideoItem>>(
        future: library.getVideosInFolder(folder),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            );
          }
          final videos = snapshot.data ?? [];
          if (videos.isEmpty) {
            return const Center(
              child: Text(
                'لا توجد فيديوهات في هذا المجلد',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 90),
            itemCount: videos.length,
            itemBuilder: (context, index) {
              final video = videos[index];
              return VideoTile(
                video: video,
                onTap: () async {
                  await context.read<PlayerProvider>().openPlaylist(videos, index);
                  if (context.mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const VideoPlayerScreen(),
                      ),
                    );
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
