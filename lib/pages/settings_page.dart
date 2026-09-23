import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_settings.dart';
import '../services/image_processor.dart';
import 'about_page.dart';

/// 设置页：输出质量/格式/文件夹/重名策略/最大边长
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late OutputSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = const OutputSettings();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await AppSettings.loadOutputSettings();
    if (!mounted) return;
    setState(() => _settings = s);
  }

  Future<void> _save() async {
    await AppSettings.saveOutputSettings(_settings);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('设置已保存'), duration: Duration(seconds: 1)),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ],
      ),
      body: ListView(
        children: [
          _section('输出格式'),
          ListTile(
            title: const Text('图片格式'),
            subtitle: Text(_formatLabel(_settings.outputFormat)),
            trailing: DropdownButton<String>(
              value: _settings.outputFormat,
              items: const [
                DropdownMenuItem(value: 'original', child: Text('跟随原图')),
                DropdownMenuItem(value: 'jpg', child: Text('JPG')),
                DropdownMenuItem(value: 'png', child: Text('PNG')),
                DropdownMenuItem(value: 'webp', child: Text('WebP')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _settings = OutputSettings(
                  jpgQuality: _settings.jpgQuality,
                  outputFormat: v,
                  maxDimension: _settings.maxDimension,
                  folderName: _settings.folderName,
                  conflictStrategy: _settings.conflictStrategy,
                  saveLocation: _settings.saveLocation,
                ));
              },
            ),
          ),
          // JPG 质量滑块（格式为 original 或 jpg 时显示）
          if (_settings.outputFormat == 'original' || _settings.outputFormat == 'jpg')
            ListTile(
              title: Text('JPG 质量：${_settings.jpgQuality}'),
              subtitle: Slider(
                value: _settings.jpgQuality.toDouble(),
                min: 50,
                max: 100,
                divisions: 10,
                label: _settings.jpgQuality.toString(),
                onChanged: (v) => setState(() => _settings = OutputSettings(
                  jpgQuality: v.round(),
                  outputFormat: _settings.outputFormat,
                  maxDimension: _settings.maxDimension,
                  folderName: _settings.folderName,
                  conflictStrategy: _settings.conflictStrategy,
                  saveLocation: _settings.saveLocation,
                )),
              ),
            ),
          const Divider(),

          _section('输出尺寸'),
          ListTile(
            title: const Text('最大边长（像素）'),
            subtitle: Text(_settings.maxDimension == null
                ? '不限制'
                : '${_settings.maxDimension} px（超过将等比缩小）'),
            trailing: SizedBox(
              width: 100,
              child: TextFormField(
                initialValue: _settings.maxDimension?.toString() ?? '',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: '不限',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  setState(() => _settings = OutputSettings(
                    jpgQuality: _settings.jpgQuality,
                    outputFormat: _settings.outputFormat,
                    maxDimension: (n != null && n > 0) ? n : null,
                    folderName: _settings.folderName,
                    conflictStrategy: _settings.conflictStrategy,
                    saveLocation: _settings.saveLocation,
                  ));
                },
              ),
            ),
          ),
          const Divider(),

          _section('输出文件夹'),
          ListTile(
            title: const Text('输出文件夹名'),
            subtitle: Text('保存到相册「${_settings.folderName}」文件夹'),
            trailing: SizedBox(
              width: 140,
              child: TextFormField(
                initialValue: _settings.folderName,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) {
                  final name = v.trim().isEmpty ? '裁剪输出' : v.trim();
                  setState(() => _settings = OutputSettings(
                    jpgQuality: _settings.jpgQuality,
                    outputFormat: _settings.outputFormat,
                    maxDimension: _settings.maxDimension,
                    folderName: name,
                    conflictStrategy: _settings.conflictStrategy,
                    saveLocation: _settings.saveLocation,
                  ));
                },
              ),
            ),
          ),
          const Divider(),

          _section('保存位置'),
          RadioListTile<String>(
            title: const Text('默认文件夹'),
            subtitle: Text('保存到相册「${_settings.folderName}」文件夹'),
            value: 'default',
            groupValue: _settings.saveLocation,
            onChanged: (v) => setState(() => _settings = OutputSettings(
              jpgQuality: _settings.jpgQuality,
              outputFormat: _settings.outputFormat,
              maxDimension: _settings.maxDimension,
              folderName: _settings.folderName,
              conflictStrategy: _settings.conflictStrategy,
              saveLocation: v ?? 'default',
            )),
          ),
          RadioListTile<String>(
            title: const Text('每次询问'),
            subtitle: const Text('每次保存前弹出文件夹选择器，选择保存位置'),
            value: 'ask',
            groupValue: _settings.saveLocation,
            onChanged: (v) => setState(() => _settings = OutputSettings(
              jpgQuality: _settings.jpgQuality,
              outputFormat: _settings.outputFormat,
              maxDimension: _settings.maxDimension,
              folderName: _settings.folderName,
              conflictStrategy: _settings.conflictStrategy,
              saveLocation: v ?? 'ask',
            )),
          ),
          const Divider(),

          _section('重名处理'),
          RadioListTile<String>(
            title: const Text('自动追加序号'),
            subtitle: const Text('文件名重复时自动添加 _1、_2 后缀'),
            value: 'append',
            groupValue: _settings.conflictStrategy,
            onChanged: (v) => setState(() => _settings = OutputSettings(
              jpgQuality: _settings.jpgQuality,
              outputFormat: _settings.outputFormat,
              maxDimension: _settings.maxDimension,
              folderName: _settings.folderName,
              conflictStrategy: v ?? 'append',
              saveLocation: _settings.saveLocation,
            )),
          ),
          RadioListTile<String>(
            title: const Text('跳过'),
            subtitle: const Text('文件名重复时跳过，不保存'),
            value: 'skip',
            groupValue: _settings.conflictStrategy,
            onChanged: (v) => setState(() => _settings = OutputSettings(
              jpgQuality: _settings.jpgQuality,
              outputFormat: _settings.outputFormat,
              maxDimension: _settings.maxDimension,
              folderName: _settings.folderName,
              conflictStrategy: v ?? 'skip',
              saveLocation: _settings.saveLocation,
            )),
          ),
          RadioListTile<String>(
            title: const Text('覆盖'),
            subtitle: const Text('文件名重复时直接覆盖旧文件'),
            value: 'overwrite',
            groupValue: _settings.conflictStrategy,
            onChanged: (v) => setState(() => _settings = OutputSettings(
              jpgQuality: _settings.jpgQuality,
              outputFormat: _settings.outputFormat,
              maxDimension: _settings.maxDimension,
              folderName: _settings.folderName,
              conflictStrategy: v ?? 'overwrite',
              saveLocation: _settings.saveLocation,
            )),
          ),
          const Divider(),

          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('关于'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AboutPage()),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _formatLabel(String fmt) {
    switch (fmt) {
      case 'jpg':
        return 'JPG（有损压缩，适合照片）';
      case 'png':
        return 'PNG（无损，适合截图）';
      case 'webp':
        return 'WebP（高压缩率）';
      default:
        return '跟随原图格式';
    }
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.blue.shade700,
        ),
      ),
    );
  }
}
