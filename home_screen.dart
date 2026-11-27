import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import '../models/video_item.dart';
import '../services/video_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/video_tile.dart';
import 'folder_videos_screen.dart';
import 'player_screen.dart';

enum SortOption { newest, oldest, nameAsc, durationDesc }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedTab = 0;
  bool _isLoading = true;
  bool _hasPermission = false;
  List<VideoItem> _allVideos = [];
  Map<String, List<VideoItem>> _folderMap = {};
  String _searchQuery = '';
  bool _isSearching = false;
  SortOption _sortOption = SortOption.newest;
  VideoItem? _lastPlayedVideo;

  @override
  void initState() {
    super.initState();
    _requestPermissionAndLoadVideos();
  }

  Future<void> _requestPermissionAndLoadVideos() async {
    setState(() => _isLoading = true);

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
      await _fetchLocalVideos();
    } else {
      _hasPermission = false;
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchLocalVideos() async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.video,
      onlyAll: true,
    );

    if (paths.isEmpty) {
      _allVideos = [];
      _folderMap = {};
      return;
    }

    final totalCount = await paths.first.assetCountAsync;
    if (totalCount == 0) {
      _allVideos = [];
      _folderMap = {};
      return;
    }

    final List<AssetEntity> entities = await paths.first.getAssetListRange(
      start: 0,
      end: totalCount,
    );

    final List<VideoItem> loaded = [];
    final Map<String, List<VideoItem>> folders = {};

    for (final entity in entities) {
      final folder = entity.relativePath ?? 'Internal Storage';
      final cleanFolder = folder.endsWith('/')
          ? folder.substring(0, folder.length - 1).split('/').last
          : folder.split('/').last;
      final finalFolderName = cleanFolder.isEmpty ? 'Root' : cleanFolder;

      final item = VideoItem(
        id: entity.id,
        title: entity.title ?? 'Untitled Video',
        folderName: finalFolderName,
        duration: Duration(seconds: entity.duration),
        createDate: entity.createDateTime,
        width: entity.width,
        height: entity.height,
        asset: entity,
      );

      loaded.add(item);
      folders.putIfAbsent(finalFolderName, () => []).add(item);
    }

    _allVideos = loaded;
    _folderMap = folders;
    _applySort();
    await _loadLastPlayed();
  }

  Future<void> _loadLastPlayed() async {
    final lastId = await VideoStorageService.getLastPlayedVideoId();
    if (lastId != null) {
      try {
        final match = _allVideos.firstWhere((v) => v.id == lastId);
        if (mounted) setState(() => _lastPlayedVideo = match);
      } catch (_) {}
    }
  }

  void _applySort() {
    setState(() {
      switch (_sortOption) {
        case SortOption.newest:
          _allVideos.sort((a, b) => b.createDate.compareTo(a.createDate));
          break;
        case SortOption.oldest:
          _allVideos.sort((a, b) => a.createDate.compareTo(b.createDate));
          break;
        case SortOption.nameAsc:
          _allVideos.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
          break;
        case SortOption.durationDesc:
          _allVideos.sort((a, b) => b.duration.compareTo(a.duration));
          break;
      }
    });
  }

  List<VideoItem> get _filteredVideos {
    if (_searchQuery.trim().isEmpty) return _allVideos;
    final q = _searchQuery.toLowerCase();
    return _allVideos
        .where((v) =>
            v.title.toLowerCase().contains(q) ||
            v.folderName.toLowerCase().contains(q))
        .toList();
  }

  void _openPlayer(List<VideoItem> list, int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(playlist: list, initialIndex: index),
      ),
    );
    _loadLastPlayed();
  }

  void _showVideoOptions(VideoItem video) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.play_circle_fill, color: AppTheme.primaryColor),
                  title: const Text('ভিডিও প্লে করুন'),
                  onTap: () {
                    Navigator.pop(ctx);
                    final idx = _allVideos.indexOf(video);
                    _openPlayer(_allVideos, idx >= 0 ? idx : 0);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.share, color: Colors.white70),
                  title: const Text('শেয়ার করুন'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final file = await video.getFile();
                    if (file != null) {
                      await Share.shareXFiles([XFile(file.path)], text: video.title);
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline, color: Colors.white70),
                  title: const Text('বিস্তারিত তথ্য'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showDetailsDialog(video);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDetailsDialog(VideoItem video) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        title: const Text('ভিডিওর তথ্য', style: TextStyle(color: AppTheme.primaryColor)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('নাম: ${video.title}'),
            const SizedBox(height: 6),
            Text('ফোল্ডার: ${video.folderName}'),
            const SizedBox(height: 6),
            Text('রেজোলিউশন: ${video.width} x ${video.height} (${video.resolutionLabel})'),
            const SizedBox(height: 6),
            Text('সময়কাল: ${Formatters.formatDuration(video.duration)}'),
            const SizedBox(height: 6),
            if (video.fileSizeBytes != null)
              Text('ফাইল সাইজ: ${Formatters.formatFileSize(video.fileSizeBytes!)}'),
            const SizedBox(height: 6),
            Text('তারিখ: ${Formatters.formatDate(video.createDate)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বন্ধ করুন', style: TextStyle(color: AppTheme.primaryColor)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'ভিডিও বা ফোল্ডার খুঁজুন...',
                  hintStyle: TextStyle(color: Colors.white54),
                  border: InputBorder.none,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.play_arrow_rounded, color: AppTheme.primaryColor, size: 26),
                  ),
                  const SizedBox(width: 10),
                  const Text('Pro Player'),
                ],
              ),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchQuery = '';
              });
            },
          ),
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort),
            color: AppTheme.cardColor,
            onSelected: (opt) {
              _sortOption = opt;
              _applySort();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: SortOption.newest, child: Text('নতুন ভিডিও আগে')),
              PopupMenuItem(value: SortOption.oldest, child: Text('পুরনো ভিডিও আগে')),
              PopupMenuItem(value: SortOption.nameAsc, child: Text('নাম অনুযায়ী (A-Z)')),
              PopupMenuItem(value: SortOption.durationDesc, child: Text('বড় ভিডিও আগে')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _requestPermissionAndLoadVideos,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : !_hasPermission
              ? _buildPermissionDeniedView()
              : _allVideos.isEmpty
                  ? _buildEmptyView()
                  : _selectedTab == 0
                      ? _buildAllVideosTab()
                      : _buildFoldersTab(),
      floatingActionButton: _lastPlayedVideo != null && _hasPermission
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.black,
              onPressed: () {
                final idx = _allVideos.indexOf(_lastPlayedVideo!);
                _openPlayer(_allVideos, idx >= 0 ? idx : 0);
              },
              icon: const Icon(Icons.play_arrow),
              label: const Text('Resume', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTab,
        onTap: (idx) => setState(() => _selectedTab = idx),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.video_library_outlined),
            activeIcon: Icon(Icons.video_library),
            label: 'সব ভিডিও',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_outlined),
            activeIcon: Icon(Icons.folder),
            label: 'ফোল্ডার',
          ),
        ],
      ),
    );
  }

  Widget _buildAllVideosTab() {
    final videos = _filteredVideos;
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _fetchLocalVideos,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 80),
        itemCount: videos.length,
        itemBuilder: (context, index) {
          final video = videos[index];
          return VideoTile(
            video: video,
            onTap: () => _openPlayer(videos, index),
            onMoreTap: () => _showVideoOptions(video),
          );
        },
      ),
    );
  }

  Widget _buildFoldersTab() {
    final folderNames = _folderMap.keys.toList()..sort();
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _fetchLocalVideos,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: folderNames.length,
        itemBuilder: (context, index) {
          final name = folderNames[index];
          final folderVideos = _folderMap[name]!;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.folder, color: AppTheme.primaryColor, size: 30),
              ),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              subtitle: Text(
                '${folderVideos.length} টি ভিডিও',
                style: TextStyle(color: Colors.grey[400]),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FolderVideosScreen(
                      folderName: name,
                      videos: folderVideos,
                      onShowOptions: _showVideoOptions,
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildPermissionDeniedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.folder_off_outlined, size: 72, color: Colors.white38),
            const SizedBox(height: 16),
            const Text(
              'স্টোরেজ পারমিশন প্রয়োজন',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'আপনার ফোনের ডাউনলোড করা বা রেকর্ড করা ভিডিওগুলো দেখানোর জন্য স্টোরেজ পারমিশন দিন।',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400]),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                await openAppSettings();
              },
              icon: const Icon(Icons.settings),
              label: const Text('সেটিংস খুলুন'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.videocam_off_outlined, size: 72, color: Colors.white38),
          const SizedBox(height: 16),
          const Text(
            'কোনো অফলাইন ভিডিও পাওয়া যায়নি',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'ফোনে ভিডিও রেকর্ড বা ডাউনলোড করলে এখানে দেখা যাবে।',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
}
