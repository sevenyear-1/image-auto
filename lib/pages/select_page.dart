import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import '../models/selected_image.dart';
import '../services/app_settings.dart';
import 'crop_page.dart';
import 'rename_page.dart';
import 'settings_page.dart';

/// 第一步：选择模式 + 批量选择图片
class SelectPage extends StatefulWidget {
  const SelectPage({super.key});

  @override
  State<SelectPage> createState() => _SelectPageState();
}

class _SelectPageState extends State<SelectPage> {
  final _picker = ImagePicker();
  final List<SelectedImage> _images = [];
  bool _picking = false;
  String _mode = 'crop';
  DateTime? _lastBackPressed;
  bool _reorderMode = false;

  @override
  void initState() {
    super.initState();
    _restoreMode();
  }

  Future<void> _restoreMode() async {
    final mode = await AppSettings.loadMode();
    if (!mounted) return;
    setState(() => _mode = mode);
  }

  Future<void> _pickImages() async {
    setState(() => _picking = true);
    try {
      final picked = await _picker.pickMultiImage(limit: 50);
      setState(() {
        for (final p in picked) {
          final file = File(p.path);
          _images.add(SelectedImage(
            path: p.path,
            fileName: file.uri.pathSegments.isNotEmpty
                ? file.uri.pathSegments.last
                : 'image_${DateTime.now().millisecondsSinceEpoch}',
            fileSize: file.lengthSync(),
          ));
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('选择图片失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// 从文件夹选择文件（crop 模式只图片，rename 模式图片+视频）
  Future<void> _pickFromFolder() async {
    setState(() => _picking = true);
    try {
      final isRename = _mode == 'rename';
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: isRename ? FileType.media : FileType.image,
        withData: false,
      );
      if (result == null) return;
      setState(() {
        for (final f in result.files) {
          if (f.path == null) continue;
          final file = File(f.path!);
          final fileName = f.name.isNotEmpty
              ? f.name
              : (file.uri.pathSegments.isNotEmpty
                  ? file.uri.pathSegments.last
                  : 'file_${DateTime.now().millisecondsSinceEpoch}');
          _images.add(SelectedImage(
            path: f.path!,
            fileName: fileName,
            fileSize: file.lengthSync(),
          ));
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('选择文件失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _remove(int index) {
    setState(() => _images.removeAt(index));
  }

  void _moveLeft(int index) {
    if (index > 0) {
      setState(() {
        final tmp = _images[index];
        _images[index] = _images[index - 1];
        _images[index - 1] = tmp;
      });
    }
  }

  void _moveRight(int index) {
    if (index < _images.length - 1) {
      setState(() {
        final tmp = _images[index];
        _images[index] = _images[index + 1];
        _images[index + 1] = tmp;
      });
    }
  }

  Future<void> _next() async {
    await AppSettings.saveMode(_mode);
    if (!mounted) return;
    if (_mode == 'crop') {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CropPage(images: List.of(_images)),
      ));
    } else {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            RenamePage(images: List.of(_images), cropRect: null, onlyRename: true),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressed == null ||
            now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('再按一次返回键退出应用'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('批量裁剪与重命名'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
          actions: [
            if (_images.isNotEmpty)
              IconButton(
                icon: Icon(_reorderMode ? Icons.check : Icons.swap_horiz),
                tooltip: _reorderMode ? '完成排序' : '排序',
                onPressed: () => setState(() => _reorderMode = !_reorderMode),
              ),
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: '设置',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ),
            ),
          ],
        ),
        body: _images.isEmpty ? _buildEmpty() : _buildGrid(),
        bottomNavigationBar: _images.isEmpty
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      minimumSize: const Size.fromHeight(52),
                      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    onPressed: _next,
                    child: Text(_mode == 'crop'
                        ? '下一步：框选裁剪区域 (${_images.length}张)'
                        : '下一步：设置命名规则 (${_images.length}张)'),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_library_outlined, size: 96, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text('选择处理模式', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _modeCard(
              title: '裁剪 + 重命名',
              subtitle: '框选裁剪区域，批量裁剪并重命名另存',
              icon: Icons.crop_rotate,
              selected: _mode == 'crop',
              onTap: () => setState(() => _mode = 'crop'),
            ),
            const SizedBox(height: 12),
            _modeCard(
              title: '仅重命名',
              subtitle: '不裁剪，直接批量修改文件名（原图复制另存）',
              icon: Icons.drive_file_rename_outline,
              selected: _mode == 'rename',
              onTap: () => setState(() => _mode = 'rename'),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                textStyle: const TextStyle(fontSize: 16),
              ),
              onPressed: _picking ? null : _pickImages,
              icon: _picking
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_picking ? '正在打开相册...' : '从相册选择'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                textStyle: const TextStyle(fontSize: 16),
              ),
              onPressed: _picking ? null : _pickFromFolder,
              icon: const Icon(Icons.folder_open),
              label: const Text('从文件夹选择'),
            ),
            const SizedBox(height: 8),
            Text(
              _mode == 'crop'
                  ? '支持一次选择多张图片，原图不会被修改'
                  : '支持一次选择多张图片或视频，原文件不会被修改',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? Colors.blue.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Colors.blue.shade700 : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 36, color: selected ? Colors.blue.shade700 : Colors.grey.shade500),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.grey)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? Colors.blue.shade700 : Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.75,
      ),
      itemCount: _images.length + 1,
      itemBuilder: (context, index) {
        if (index == _images.length) {
          return _buildAddTile();
        }
        final img = _images[index];
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                color: Colors.black,
                child: img.isVideo
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: Icon(Icons.videocam, size: 48, color: Colors.white54),
                          ),
                        ],
                      )
                    : Image.file(File(img.path), fit: BoxFit.contain),
              ),
            ),
            // 序号标签
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            // 删除按钮
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () => _remove(index),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
            // 排序模式下的左右箭头
            if (_reorderMode)
              Positioned(
                bottom: 4,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: index > 0 ? () => _moveLeft(index) : null,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.arrow_back, size: 16,
                          color: index > 0 ? Colors.white : Colors.white24),
                      ),
                    ),
                    GestureDetector(
                      onTap: index < _images.length - 1 ? () => _moveRight(index) : null,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.arrow_forward, size: 16,
                          color: index < _images.length - 1 ? Colors.white : Colors.white24),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAddTile() {
    return InkWell(
      onTap: _picking ? null : _showPickSheet,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 40, color: Colors.grey.shade500),
            const Text('继续添加', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  /// 弹出选择来源菜单（相册 / 文件夹）
  void _showPickSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('从相册选择'),
              subtitle: Text(_mode == 'crop' ? '选择图片' : '选择图片或视频'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImages();
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('从文件夹选择'),
              subtitle: Text(_mode == 'crop' ? '浏览文件夹选择图片' : '浏览文件夹选择图片或视频'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickFromFolder();
              },
            ),
          ],
        ),
      ),
    );
  }
}