import 'package:shared_preferences/shared_preferences.dart';

class VideoStorageService {
  static const String _positionPrefix = 'video_pos_';
  static const String _watchedPrefix = 'video_watched_';
  static const String _lastPlayedIdKey = 'last_played_video_id';

  static Future<void> savePlaybackPosition(String videoId, int positionMs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_positionPrefix$videoId', positionMs);
    await prefs.setBool('$_watchedPrefix$videoId', true);
    await prefs.setString(_lastPlayedIdKey, videoId);
  }

  static Future<int> getPlaybackPosition(String videoId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('$_positionPrefix$videoId') ?? 0;
  }

  static Future<bool> isWatched(String videoId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_watchedPrefix$videoId') ?? false;
  }

  static Future<String?> getLastPlayedVideoId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastPlayedIdKey);
  }
}
