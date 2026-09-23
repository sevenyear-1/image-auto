import 'package:flutter/services.dart';

/// 通过原生 MediaStore 保存文件（图片/视频）到相册指定文件夹
class SaveService {
  static const MethodChannel _channel = MethodChannel('com.cropper.app/save');

  /// 保存文件字节到相册
  /// [fileName] 含扩展名
  /// [mimeType] 如 image/jpeg、video/mp4
  /// [isVideo] 是否视频（决定走 MediaStore.Video 还是 Images）
  /// [folderName] 输出文件夹名（如 "裁剪输出"）
  /// [targetDir] 用户指定的目标目录绝对路径（"每次询问"模式），null 则用默认 folderName
  /// [conflictStrategy] 重名策略：append(追加序号) / skip(跳过) / overwrite(覆盖)
  /// 返回保存路径；skip 策略下如果重名返回 "__SKIPPED__"
  static Future<String> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    bool isVideo = false,
    String folderName = '裁剪输出',
    String? targetDir,
    String conflictStrategy = 'append',
  }) async {
    final result = await _channel.invokeMethod<String>('saveFile', {
      'bytes': bytes,
      'fileName': fileName,
      'mimeType': mimeType,
      'isVideo': isVideo,
      'folderName': folderName,
      'targetDir': targetDir,
      'conflictStrategy': conflictStrategy,
    });
    if (result == null) {
      throw Exception('保存失败：未返回路径');
    }
    return result;
  }

  /// 打开系统相册查看指定文件夹
  static Future<void> openAlbum(String folderName) async {
    await _channel.invokeMethod('openAlbum', {
      'folderName': folderName,
    });
  }
}
