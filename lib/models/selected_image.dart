import 'dart:io';

/// 选中的图片模型
class SelectedImage {
  final String path;
  final String fileName;
  final int fileSize;

  SelectedImage({required this.path, required this.fileName, required this.fileSize});

  String get extension {
    final dot = fileName.lastIndexOf('.');
    return dot >= 0 ? fileName.substring(dot + 1).toLowerCase() : 'jpg';
  }

  String get nameWithoutExt {
    final dot = fileName.lastIndexOf('.');
    return dot >= 0 ? fileName.substring(0, dot) : fileName;
  }

  bool get exists => File(path).existsSync();
}
