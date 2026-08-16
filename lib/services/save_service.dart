import 'package:flutter/services.dart';

/// 通过原生 MediaStore 保存图片到相册指定文件夹
class SaveService {
  static const MethodChannel _channel = MethodChannel('com.cropper.app/save');

  /// 保存图片字节到相册
  /// [fileName] 含扩展名
  /// [mimeType] 如 image/jpeg
  /// [folderName] 输出文件夹名（如 "裁剪输出"）
  /// [conflictStrategy] 重名策略：append(追加序号) / skip(跳过) / overwrite(覆盖)
  /// 返回保存路径；skip 策略下如果重名返回 "__SKIPPED__"
  static Future<String> saveImage({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String folderName = '裁剪输出',
    String conflictStrategy = 'append',
  }) async {
    final result = await _channel.invokeMethod<String>('saveImage', {
      'bytes': bytes,
      'fileName': fileName,
      'mimeType': mimeType,
      'folderName': folderName,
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
