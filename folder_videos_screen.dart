import 'package:flutter/material.dart';
import '../models/video_item.dart';
import '../widgets/video_tile.dart';
import 'player_screen.dart';

class FolderVideosScreen extends StatelessWidget {
  final String folderName;
  final List<VideoItem> videos;
  final Function(VideoItem) onShowOptions;

  const FolderVideosScreen({
    super.key,
    required this.folderName,
    required this.videos,
    required this.onShowOptions,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(folderName),
            Text(
              '${videos.length} টি ভিডিও',
              style: TextStyle(color: Colors.grey[400], fontSize: 12),
            ),
          ],
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: videos.length,
        itemBuilder: (context, index) {
          final video = videos[index];
          return VideoTile(
            video: video,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlayerScreen(
                    playlist: videos,
                    initialIndex: index,
                  ),
                ),
              );
            },
            onMoreTap: () => onShowOptions(video),
          );
        },
      ),
    );
  }
}
