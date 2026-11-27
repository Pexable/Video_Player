import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/video_item.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class VideoTile extends StatefulWidget {
  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback onMoreTap;

  const VideoTile({
    super.key,
    required this.video,
    required this.onTap,
    required this.onMoreTap,
  });

  @override
  State<VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<VideoTile> {
  Uint8List? _thumb;
  int? _fileSize;

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  Future<void> _loadMetadata() async {
    if (widget.video.thumbnail != null) {
      _thumb = widget.video.thumbnail;
    } else {
      final data = await widget.video.asset.thumbnailDataWithSize(
        const ThumbnailSize(320, 180),
        quality: 80,
      );
      widget.video.thumbnail = data;
      if (mounted) setState(() => _thumb = data);
    }

    if (widget.video.fileSizeBytes != null) {
      _fileSize = widget.video.fileSizeBytes;
    } else {
      final file = await widget.video.asset.originFile;
      if (file != null && await file.exists()) {
        final len = await file.length();
        widget.video.fileSizeBytes = len;
        if (mounted) setState(() => _fileSize = len);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            // Thumbnail with Duration & Resolution Badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 132,
                    height: 78,
                    color: Colors.black45,
                    child: _thumb != null
                        ? Image.memory(_thumb!, fit: BoxFit.cover)
                        : const Center(
                            child: Icon(Icons.movie_outlined, color: Colors.white38, size: 32),
                          ),
                  ),
                ),
                Positioned(
                  top: 5,
                  left: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.video.resolutionLabel,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 5,
                  right: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.78),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      Formatters.formatDuration(widget.video.duration),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            // Video Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.folder_outlined, size: 13, color: Colors.grey[400]),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          widget.video.folderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[400], fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_fileSize != null ? Formatters.formatFileSize(_fileSize!) : '...'}  •  ${Formatters.formatDate(widget.video.createDate)}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white70),
              onPressed: widget.onMoreTap,
            ),
          ],
        ),
      ),
    );
  }
}
