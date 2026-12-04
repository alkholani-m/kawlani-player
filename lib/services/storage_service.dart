import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _progressPrefix = 'video_progress_';
  static const String _recentKey = 'recent_videos';
  static const String _subtitleSizeKey = 'subtitle_font_size';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<void> saveVideoProgress(String videoId, int positionMs, int durationMs) async {
    if (durationMs <= 0) return;
    // إذا وصل الفيديو لنهايته (أكثر من 96%) نعيد التقدم للصفر
    if (positionMs / durationMs >= 0.96) {
      await _prefs.remove('$_progressPrefix$videoId');
    } else {
      await _prefs.setInt('$_progressPrefix$videoId', positionMs);
    }
  }

  int getVideoProgress(String videoId) {
    return _prefs.getInt('$_progressPrefix$videoId') ?? 0;
  }

  Future<void> addToRecent(String videoId) async {
    final list = getRecentIds();
    list.remove(videoId);
    list.insert(0, videoId);
    if (list.length > 30) {
      list.removeRange(30, list.length);
    }
    await _prefs.setString(_recentKey, jsonEncode(list));
  }

  List<String> getRecentIds() {
    final raw = _prefs.getString(_recentKey);
    if (raw == null) return [];
    try {
      return List<String>.from(jsonDecode(raw));
    } catch (_) {
      return [];
    }
  }

  double getSubtitleFontSize() {
    return _prefs.getDouble(_subtitleSizeKey) ?? 38.0;
  }

  Future<void> setSubtitleFontSize(double size) async {
    await _prefs.setDouble(_subtitleSizeKey, size);
  }
}
