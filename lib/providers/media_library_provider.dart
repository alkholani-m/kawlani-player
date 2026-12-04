import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/video_item.dart';
import '../services/storage_service.dart';

enum SortOption { dateDesc, nameAsc, sizeDesc, durationDesc }

class MediaLibraryProvider extends ChangeNotifier {
  final StorageService storageService;

  MediaLibraryProvider({required this.storageService});

  bool _isLoading = false;
  bool _hasPermission = false;
  String _searchQuery = '';
  SortOption _sortOption = SortOption.dateDesc;

  List<VideoItem> _allVideos = [];
  List<VideoFolder> _folders = [];
  final Map<String, Uint8List> _thumbnailCache = {};

  bool get isLoading => _isLoading;
  bool get hasPermission => _hasPermission;
  String get searchQuery => _searchQuery;
  SortOption get sortOption => _sortOption;
  List<VideoFolder> get folders => _folders;

  List<VideoItem> get videos {
    var list = List<VideoItem>.from(_allVideos);
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where((v) =>
              v.title.toLowerCase().contains(q) ||
              v.folderName.toLowerCase().contains(q))
          .toList();
    }
    _applySort(list);
    return list;
  }

  List<VideoItem> get recentVideos {
    final recentIds = storageService.getRecentIds();
    final map = {for (final v in _allVideos) v.id: v};
    return recentIds.map((id) => map[id]).whereType<VideoItem>().toList();
  }

  void _applySort(List<VideoItem> list) {
    switch (_sortOption) {
      case SortOption.dateDesc:
        list.sort((a, b) => b.dateModified.compareTo(a.dateModified));
        break;
      case SortOption.nameAsc:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case SortOption.sizeDesc:
        list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
        break;
      case SortOption.durationDesc:
        list.sort((a, b) => b.duration.compareTo(a.duration));
        break;
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  Future<void> requestPermissionsAndLoad() async {
    _isLoading = true;
    notifyListeners();

    // طلب صلاحية الإشعارات لأندرويد 13+ بصمت دون تعطيل التدفق
    await Permission.notification.request();

    final PermissionState ps = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.video,
          mediaLocation: false,
        ),
      ),
    );

    if (ps.isAuth || ps.hasAccess) {
      _hasPermission = true;
      await loadVideosAndFolders();
    } else {
      _hasPermission = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadVideosAndFolders() async {
    _isLoading = true;
    notifyListeners();

    try {
      final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        filterOption: FilterOptionGroup(
          orders: [
            const OrderOption(type: OrderOptionType.updateDate, asc: false),
          ],
        ),
      );

      final List<VideoFolder> loadedFolders = [];
      final List<VideoItem> loadedVideos = [];
      final Set<String> seenIds = {};

      for (final pathEntity in paths) {
        final count = await pathEntity.assetCountAsync;
        if (count == 0) continue;

        if (!pathEntity.isAll) {
          loadedFolders.add(
            VideoFolder(
              id: pathEntity.id,
              name: pathEntity.name,
              videoCount: count,
              pathEntity: pathEntity,
            ),
          );
        }

        final assets = await pathEntity.getAssetListRange(start: 0, end: count);
        for (final asset in assets) {
          if (seenIds.contains(asset.id)) continue;
          seenIds.add(asset.id);

          final file = await asset.originFile ?? await asset.file;
          if (file == null) continue;

          final folderName = file.parent.path.split(Platform.pathSeparator).last;
          loadedVideos.add(
            VideoItem(
              id: asset.id,
              title: asset.title ?? file.uri.pathSegments.last,
              path: file.path,
              folderName: folderName,
              duration: asset.videoDuration,
              sizeBytes: file.existsSync() ? file.lengthSync() : 0,
              width: asset.width,
              height: asset.height,
              dateModified: asset.modifiedDateTime,
              asset: asset,
              cachedThumbnail: _thumbnailCache[asset.id],
            ),
          );
        }
      }

      loadedFolders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _folders = loadedFolders;
      _allVideos = loadedVideos;
    } catch (e) {
      debugPrint('Error loading videos: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<List<VideoItem>> getVideosInFolder(VideoFolder folder) async {
    final count = await folder.pathEntity.assetCountAsync;
    final assets = await folder.pathEntity.getAssetListRange(start: 0, end: count);
    final List<VideoItem> folderVideos = [];

    for (final asset in assets) {
      final existing = _allVideos.where((v) => v.id == asset.id).firstOrNull;
      if (existing != null) {
        folderVideos.add(existing);
        continue;
      }
      final file = await asset.originFile ?? await asset.file;
      if (file == null) continue;
      folderVideos.add(
        VideoItem(
          id: asset.id,
          title: asset.title ?? file.uri.pathSegments.last,
          path: file.path,
          folderName: folder.name,
          duration: asset.videoDuration,
          sizeBytes: file.existsSync() ? file.lengthSync() : 0,
          width: asset.width,
          height: asset.height,
          dateModified: asset.modifiedDateTime,
          asset: asset,
          cachedThumbnail: _thumbnailCache[asset.id],
        ),
      );
    }
    _applySort(folderVideos);
    return folderVideos;
  }

  Future<Uint8List?> getThumbnail(VideoItem video) async {
    if (video.cachedThumbnail != null) return video.cachedThumbnail;
    if (_thumbnailCache.containsKey(video.id)) {
      video.cachedThumbnail = _thumbnailCache[video.id];
      return video.cachedThumbnail;
    }
    if (video.asset == null) return null;

    final data = await video.asset!.thumbnailDataWithSize(
      const ThumbnailSize(320, 180),
      quality: 80,
    );
    if (data != null) {
      _thumbnailCache[video.id] = data;
      video.cachedThumbnail = data;
    }
    return data;
  }
}
