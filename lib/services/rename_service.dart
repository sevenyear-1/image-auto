/// 重命名模板解析服务
/// 支持变量：{prefix} 前缀、{seq} 序号、{date} 日期(yyyyMMdd)、{original} 原文件名
class RenameService {
  /// 解析模板，生成序号部分的占位格式
  /// 例如 {seq} -> %03d（3位补零），{seq:2} -> %02d
  static String? parseSeqFormat(String template) {
    final match = RegExp(r'\{seq(?::(\d+))?\}').firstMatch(template);
    if (match == null) return null;
    final digits = int.tryParse(match.group(1) ?? '') ?? 3;
    return '%0${digits}d';
  }

  /// 根据模板生成文件名（不含扩展名）
  /// [template] 如 product_{date}_{seq}
  /// [prefix] 如 product（对应 {prefix}）
  /// [seq] 序号（从 startSeq 开始）
  /// [original] 原文件名（不含扩展名）
  /// [dateStr] 日期字符串 yyyyMMdd
  static String buildName({
    required String template,
    required String prefix,
    required int seq,
    required String original,
    required String dateStr,
    int seqDigits = 3,
  }) {
    var name = template
        .replaceAll('{prefix}', prefix)
        .replaceAll('{date}', dateStr)
        .replaceAll('{original}', original);

    // 处理序号 {seq} 或 {seq:5}
    name = name.replaceAllMapped(RegExp(r'\{seq(?::(\d+))?\}'), (m) {
      final digits = int.tryParse(m.group(1) ?? '') ?? seqDigits;
      return seq.toString().padLeft(digits, '0');
    });

    // 清理非法字符（Windows/Android 文件系统）
    name = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (name.isEmpty) name = 'image_$seq';
    return name;
  }

  /// 预览文件名列表
  static List<String> previewNames({
    required String template,
    required String prefix,
    required int startSeq,
    required List<String> originalNames,
    required String dateStr,
    int seqDigits = 3,
  }) {
    return List.generate(originalNames.length, (i) {
      return buildName(
        template: template,
        prefix: prefix,
        seq: startSeq + i,
        original: originalNames[i],
        dateStr: dateStr,
        seqDigits: seqDigits,
      );
    });
  }

  /// 检查模板是否合法（必须包含至少一个变量，否则所有文件重名）
  static String? validateTemplate(String template) {
    if (template.trim().isEmpty) {
      return '模板不能为空';
    }
    final hasVariable = template.contains('{seq}') ||
        template.contains(RegExp(r'\{seq:\d+\}')) ||
        template.contains('{prefix}') ||
        template.contains('{date}') ||
        template.contains('{original}');
    if (!hasVariable) {
      return '模板中至少需要包含一个变量，否则文件会重名';
    }
    return null;
  }

  /// 模板中是否包含序号变量（用于提示）
  static bool hasSeq(String template) {
    return template.contains('{seq}') || template.contains(RegExp(r'\{seq:\d+\}'));
  }
}
