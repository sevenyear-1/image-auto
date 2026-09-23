import 'package:shared_preferences/shared_preferences.dart';

import '../models/crop_rect.dart';
import 'image_processor.dart';

/// 持久化设置：裁剪框 + 命名模板 + 输出设置
class AppSettings {
  static const _kCropRect = 'crop_rect';
  static const _kTemplate = 'rename_template';
  static const _kPrefix = 'rename_prefix';
  static const _kStartSeq = 'rename_start_seq';
  static const _kMode = 'app_mode';

  // 输出设置
  static const _kJpgQuality = 'output_jpg_quality';
  static const _kOutputFormat = 'output_format';
  static const _kMaxDimension = 'output_max_dimension';
  static const _kFolderName = 'output_folder_name';
  static const _kConflictStrategy = 'output_conflict_strategy';
  static const _kSaveLocation = 'output_save_location';

  // ---------- 裁剪框 ----------
  static Future<void> saveCropRect(CropRect rect) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kCropRect, '${rect.left},${rect.top},${rect.right},${rect.bottom}');
  }

  static Future<CropRect?> loadCropRect() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_kCropRect);
    if (s == null) return null;
    final parts = s.split(',').map((e) => double.tryParse(e)).toList();
    if (parts.length != 4 || parts.any((p) => p == null)) return null;
    final rect = CropRect(
      left: parts[0]!,
      top: parts[1]!,
      right: parts[2]!,
      bottom: parts[3]!,
    );
    return rect.valid ? rect : null;
  }

  // ---------- 命名模板 ----------
  static Future<void> saveRenameSettings({
    required String template,
    required String prefix,
    required int startSeq,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTemplate, template);
    await prefs.setString(_kPrefix, prefix);
    await prefs.setInt(_kStartSeq, startSeq);
  }

  static Future<({String template, String prefix, int startSeq})?>
      loadRenameSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final template = prefs.getString(_kTemplate);
    if (template == null) return null;
    final prefix = prefs.getString(_kPrefix) ?? '';
    final startSeq = prefs.getInt(_kStartSeq) ?? 1;
    return (template: template, prefix: prefix, startSeq: startSeq);
  }

  // ---------- 模式 ----------
  static Future<void> saveMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMode, mode);
  }

  static Future<String> loadMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kMode) ?? 'crop';
  }

  // ---------- 输出设置 ----------
  static Future<void> saveOutputSettings(OutputSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kJpgQuality, settings.jpgQuality);
    await prefs.setString(_kOutputFormat, settings.outputFormat);
    await prefs.setInt(_kMaxDimension, settings.maxDimension ?? 0);
    await prefs.setString(_kFolderName, settings.folderName);
    await prefs.setString(_kConflictStrategy, settings.conflictStrategy);
    await prefs.setString(_kSaveLocation, settings.saveLocation);
  }

  static Future<OutputSettings> loadOutputSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return OutputSettings(
      jpgQuality: prefs.getInt(_kJpgQuality) ?? 95,
      outputFormat: prefs.getString(_kOutputFormat) ?? 'original',
      maxDimension: (prefs.getInt(_kMaxDimension) ?? 0) > 0
          ? prefs.getInt(_kMaxDimension)
          : null,
      folderName: prefs.getString(_kFolderName) ?? '裁剪输出',
      conflictStrategy: prefs.getString(_kConflictStrategy) ?? 'append',
      saveLocation: prefs.getString(_kSaveLocation) ?? 'default',
    );
  }
}
