import 'dart:io';
import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

class VideoItem {
  final String id;
  final String title;
  final String folderName;
  final Duration duration;
  final DateTime createDate;
  final int width;
  final int height;
  final AssetEntity asset;
  Uint8List? thumbnail;
  int? fileSizeBytes;

  VideoItem({
    required this.id,
    required this.title,
    required this.folderName,
    required this.duration,
    required this.createDate,
    required this.width,
    required this.height,
    required this.asset,
    this.thumbnail,
    this.fileSizeBytes,
  });

  String get resolutionLabel {
    if (height >= 2160 || width >= 3840) return '4K';
    if (height >= 1080 || width >= 1920) return '1080p';
    if (height >= 720 || width >= 1280) return '720p';
    return 'SD';
  }

  Future<File?> getFile() => asset.file;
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
