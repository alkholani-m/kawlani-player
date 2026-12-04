import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

class VideoItem {
  final String id;
  final String title;
  final String path;
  final String folderName;
  final Duration duration;
  final int sizeBytes;
  final int width;
  final int height;
  final DateTime dateModified;
  final AssetEntity? asset;
  final bool isNetwork;
  Uint8List? cachedThumbnail;

  VideoItem({
    required this.id,
    required this.title,
    required this.path,
    required this.folderName,
    required this.duration,
    this.sizeBytes = 0,
    this.width = 0,
    this.height = 0,
    required this.dateModified,
    this.asset,
    this.isNetwork = false,
    this.cachedThumbnail,
  });

  String get resolutionLabel {
    if (height >= 2160) return '4K';
    if (height >= 1440) return '2K';
    if (height >= 1080) return '1080p';
    if (height >= 720) return '720p';
    if (height >= 480) return '480p';
    if (height > 0) return '${height}p';
    return 'HD';
  }
}

class VideoFolder {
  final String id;
  final String name;
  final int videoCount;
  final AssetPathEntity pathEntity;

  VideoFolder({
    required this.id,
    required this.name,
    required this.videoCount,
    required this.pathEntity,
  });
}
