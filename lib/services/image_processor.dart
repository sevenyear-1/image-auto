import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';

import '../models/selected_image.dart';

/// 裁剪结果
class CropResult {
  final String path;
  final String newName;
  final String originalName;
  final bool success;
  final String? error;
  final bool skipped; // 重名跳过

  CropResult({
    required this.path,
    required this.newName,
    required this.originalName,
    required this.success,
    this.error,
    this.skipped = false,
  });
}

/// 输出设置
class OutputSettings {
  final int jpgQuality; // 50-100
  final String outputFormat; // 'original' | 'jpg' | 'png' | 'webp'
  final int? maxDimension; // null = 不限制
  final String folderName;
  final String conflictStrategy; // 'append' | 'skip' | 'overwrite'
  final String saveLocation; // 'default' | 'ask'（每次询问）

  const OutputSettings({
    this.jpgQuality = 95,
    this.outputFormat = 'original',
    this.maxDimension,
    this.folderName = '裁剪输出',
    this.conflictStrategy = 'append',
    this.saveLocation = 'default',
  });

  /// 根据输出格式和原图扩展名确定最终扩展名
  String extensionFor(String originalExt) {
    switch (outputFormat) {
      case 'jpg':
        return 'jpg';
      case 'png':
        return 'png';
      case 'webp':
        return 'webp';
      default:
        return originalExt.isEmpty ? 'jpg' : originalExt;
    }
  }

  /// mime type
  String mimeTypeFor(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      case 'gif':
        return 'image/gif';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mkv':
        return 'video/x-matroska';
      case 'webm':
        return 'video/webm';
      case '3gp':
        return 'video/3gpp';
      case 'm4v':
        return 'video/x-m4v';
      case 'avi':
        return 'video/x-msvideo';
      case 'flv':
        return 'video/x-flv';
      case 'wmv':
        return 'video/x-ms-wmv';
      default:
        return 'image/jpeg';
    }
  }
}

/// 图片处理服务：解码 + 裁剪 + 编码
class ImageProcessor {
  /// 裁剪 + 编码
  static Uint8List cropAndEncode({
    required img.Image decoded,
    required int cropX,
    required int cropY,
    required int cropWidth,
    required int cropHeight,
    required String imageExt,
    required OutputSettings settings,
  }) {
    // 安全裁剪边界
    final cx = cropX.clamp(0, decoded.width - 1);
    final cy = cropY.clamp(0, decoded.height - 1);
    final cw = cropWidth.clamp(1, decoded.width - cx);
    final ch = cropHeight.clamp(1, decoded.height - cy);

    var cropped = img.copyCrop(decoded, x: cx, y: cy, width: cw, height: ch);

    // 最大边长限制
    if (settings.maxDimension != null && settings.maxDimension! > 0) {
      final maxDim = settings.maxDimension!;
      if (cropped.width > maxDim || cropped.height > maxDim) {
        if (cropped.width >= cropped.height) {
          cropped = img.copyResize(cropped, width: maxDim);
        } else {
          cropped = img.copyResize(cropped, height: maxDim);
        }
      }
    }

    // 确定输出格式
    final fmt = settings.outputFormat == 'original' ? imageExt : settings.outputFormat;

    switch (fmt) {
      case 'png':
        return Uint8List.fromList(img.encodePng(cropped));
      case 'webp':
        return Uint8List.fromList(img.encodeWebP(cropped));
      case 'bmp':
        return Uint8List.fromList(img.encodeBmp(cropped));
      case 'gif':
        return Uint8List.fromList(img.encodeGif(cropped));
      case 'jpg':
      case 'jpeg':
      default:
        return Uint8List.fromList(img.encodeJpg(cropped, quality: settings.jpgQuality));
    }
  }

  /// 获取图片原始尺寸
  static Future<(int, int)> getDimensions(SelectedImage image) async {
    final bytes = await File(image.path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw Exception('无法解码图片');
    return (decoded.width, decoded.height);
  }
}
