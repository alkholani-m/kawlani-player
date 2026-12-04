import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/video_item.dart';
import '../providers/media_library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/video_tile.dart';
import 'folder_videos_screen.dart';
import 'video_player_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTab = 0;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MediaLibraryProvider>().requestPermissionsAndLoad();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openVideo(List<VideoItem> list, int index) async {
    await context.read<PlayerProvider>().openPlaylist(list, index);
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const VideoPlayerScreen()),
      );
    }
  }

  Future<void> _pickExternalVideoFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result != null && result.files.single.path != null) {
      final file = result.files.single;
      final item = VideoItem(
        id: file.path!,
        title: file.name,
        path: file.path!,
        folderName: 'ملف خارجي',
        duration: Duration.zero,
        sizeBytes: file.size,
        dateModified: DateTime.now(),
      );
      await _openVideo([item], 0);
    }
  }

  void _showNetworkStreamDialog() {
    final urlController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'تشغيل رابط مباشر (URL)',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: urlController,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'https://example.com/video.mp4 أو .m3u8',
            hintStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primaryColor),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              final url = urlController.text.trim();
              if (url.isEmpty) return;
              Navigator.pop(ctx);
              final item = VideoItem(
                id: url,
                title: url.split('/').last.isNotEmpty
                    ? url.split('/').last
                    : 'بث مباشر',
                path: url,
                folderName: 'بث شبكي',
                duration: Duration.zero,
                dateModified: DateTime.now(),
                isNetwork: true,
              );
              await _openVideo([item], 0);
            },
            child: const Text('تشغيل'),
          ),
        ],
      ),
    );
  }

  void _showVideoPropertiesDialog(VideoItem video) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: Text(
          video.title,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _propRow('المسار:', video.path),
            _propRow('الحجم:', Formatters.formatFileSize(video.sizeBytes)),
            _propRow('الدقة:', '${video.width} × ${video.height} (${video.resolutionLabel})'),
            _propRow('المدة:', Formatters.formatDuration(video.duration)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _propRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<MediaLibraryProvider>();
    final playerProvider = context.watch<PlayerProvider>();

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'ابحث عن فيديو أو مجلد...',
                  hintStyle: TextStyle(color: AppTheme.textSecondary),
                  border: InputBorder.none,
                ),
                onChanged: library.setSearchQuery,
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: AppTheme.primaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('Kawlani Player'),
                ],
              ),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search_rounded),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  library.setSearchQuery('');
                }
              });
            },
          ),
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort_rounded),
            color: AppTheme.surfaceDark,
            onSelected: library.setSortOption,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: SortOption.dateDesc,
                child: Text('الأحدث أولاً'),
              ),
              PopupMenuItem(
                value: SortOption.nameAsc,
                child: Text('الاسم (أ - ي)'),
              ),
              PopupMenuItem(
                value: SortOption.sizeDesc,
                child: Text('الأكبر حجماً'),
              ),
              PopupMenuItem(
                value: SortOption.durationDesc,
                child: Text('الأطول مدة'),
              ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            color: AppTheme.surfaceDark,
            onSelected: (val) {
              if (val == 'stream') _showNetworkStreamDialog();
              if (val == 'file') _pickExternalVideoFile();
              if (val == 'refresh') library.loadVideosAndFolders();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'stream',
                child: Row(
                  children: [
                    Icon(Icons.link_rounded, color: AppTheme.primaryColor, size: 20),
                    SizedBox(width: 10),
                    Text('تشغيل رابط مباشر (URL)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'file',
                child: Row(
                  children: [
                    Icon(Icons.folder_open_rounded, color: AppTheme.primaryColor, size: 20),
                    SizedBox(width: 10),
                    Text('فتح ملف من مدير الملفات'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(Icons.refresh_rounded, color: AppTheme.primaryColor, size: 20),
                    SizedBox(width: 10),
                    Text('تحديث القائمة'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(library),
      // شريط مصغر للتشغيل في الخلفية عند تفعيل وضع الصوت
      bottomSheet: playerProvider.isBackgroundAudio && playerProvider.currentVideo != null
          ? Container(
              color: AppTheme.surfaceDark,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.headphones_rounded, color: AppTheme.primaryColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        await playerProvider.disableBackgroundAudioMode();
                        if (mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const VideoPlayerScreen(),
                            ),
                          );
                        }
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playerProvider.currentVideo!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          const Text(
                            'يعمل في الخلفية • اضغط للعودة للفيديو',
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  StreamBuilder<bool>(
                    stream: playerProvider.player.stream.playing,
                    builder: (context, snapshot) {
                      final playing =
                          snapshot.data ?? playerProvider.player.state.playing;
                      return IconButton(
                        onPressed: () => playerProvider.player.playOrPause(),
                        icon: Icon(
                          playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                  IconButton(
                    onPressed: () => playerProvider.stopPlaybackAndCleanup(),
                    icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                  ),
                ],
              ),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        onTap: (index) => setState(() => _currentTab = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.video_library_rounded),
            label: 'الفيديوهات',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_rounded),
            label: 'المجلدات',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_rounded),
            label: 'السجل',
          ),
        ],
      ),
    );
  }

  Widget _buildBody(MediaLibraryProvider library) {
    if (library.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    }

    if (!library.hasPermission) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.folder_off_rounded,
                size: 64,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 16),
              const Text(
                'يرجى منح صلاحية الوصول إلى الفيديوهات لعرض مكتبتك',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.black,
                ),
                onPressed: library.requestPermissionsAndLoad,
                child: const Text('منح الصلاحية الآن'),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentTab == 0) {
      final videos = library.videos;
      if (videos.isEmpty) {
        return const Center(
          child: Text(
            'لا توجد فيديوهات على الجهاز',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        );
      }
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: library.loadVideosAndFolders,
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 90),
          itemCount: videos.length,
          itemBuilder: (context, index) {
            final video = videos[index];
            return VideoTile(
              video: video,
              onTap: () => _openVideo(videos, index),
              onInfoTap: () => _showVideoPropertiesDialog(video),
            );
          },
        ),
      );
    }

    if (_currentTab == 1) {
      final folders = library.folders;
      if (folders.isEmpty) {
        return const Center(
          child: Text(
            'لا توجد مجلدات فيديو',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        );
      }
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: library.loadVideosAndFolders,
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 90),
          itemCount: folders.length,
          itemBuilder: (context, index) {
            final folder = folders[index];
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.folder_rounded,
                    color: AppTheme.primaryColor,
                    size: 28,
                  ),
                ),
                title: Text(
                  folder.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  '${folder.videoCount} فيديو',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FolderVideosScreen(folder: folder),
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
    }

    final recent = library.recentVideos;
    if (recent.isEmpty) {
      return const Center(
        child: Text(
          'سجل المشاهدة فارغ حالياً',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 90),
      itemCount: recent.length,
      itemBuilder: (context, index) {
        final video = recent[index];
        return VideoTile(
          video: video,
          onTap: () => _openVideo(recent, index),
          onInfoTap: () => _showVideoPropertiesDialog(video),
        );
      },
    );
  }
}
