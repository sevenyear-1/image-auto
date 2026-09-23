import 'dart:io';

/// 选中的文件模型（图片/视频）
class SelectedImage {
  final String path;
  final String fileName;
  final int fileSize;

  SelectedImage({required this.path, required this.fileName, required this.fileSize});

  /// 常见视频扩展名
  static const Set<String> _videoExts = {
    'mp4', 'mov', 'avi', 'mkv', 'webm', '3gp', 'm4v', 'flv', 'wmv',
  };

  String get extension {
    final dot = fileName.lastIndexOf('.');
    return dot >= 0 ? fileName.substring(dot + 1).toLowerCase() : 'jpg';
  }

  String get nameWithoutExt {
    final dot = fileName.lastIndexOf('.');
    return dot >= 0 ? fileName.substring(0, dot) : fileName;
  }

  /// 是否是视频文件
  bool get isVideo => _videoExts.contains(extension);

  bool get exists => File(path).existsSync();
}
