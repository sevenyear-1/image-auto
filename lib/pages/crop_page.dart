import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../models/crop_rect.dart';
import '../models/selected_image.dart';
import '../services/app_settings.dart';
import '../widgets/crop_editor.dart';
import 'rename_page.dart';

/// 第二步：框选裁剪区域
/// 本页面只做编排（缩略图切换），
/// 裁剪交互全部委托给 CropEditor（内部使用 crop_your_image 库）
class CropPage extends StatefulWidget {
  final List<SelectedImage> images;

  const CropPage({super.key, required this.images});

  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  CropRect _cropRect = const CropRect();
  int _currentIndex = 0;
  late final PageController _pageController = PageController();
  Uint8List? _displayBytes; // 第一张图原始字节
  bool _imageReady = false;
  (int, int)? _imageSize; // 第一张图尺寸（宽, 高）
  int _cropGen = 0; // 每次重置/全选时 +1，强制裁剪编辑器重建

  SelectedImage get _current => widget.images[_currentIndex];

  @override
  void initState() {
    super.initState();
    _restoreSettings();
    _prepareFirstImage();
  }

  Future<void> _restoreSettings() async {
    final savedRect = await AppSettings.loadCropRect();
    if (!mounted) return;
    setState(() {
      if (savedRect != null) _cropRect = savedRect;
    });
  }

  /// 读取第一张图 → 直接交给裁剪编辑器（截图无方向问题，不做任何转换）
  Future<void> _prepareFirstImage() async {
    setState(() => _imageReady = false);
    try {
      final bytes = await File(widget.images.first.path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception('无法解码图片');
      if (!mounted) return;
      setState(() {
        _displayBytes = bytes;
        _imageSize = (decoded.width, decoded.height);
        _imageReady = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('读取图片失败: $e')),
        );
      }
    }
  }

  void _selectAll() {
    setState(() {
      _cropRect = const CropRect(left: 0, top: 0, right: 1, bottom: 1);
      _cropGen++; // 强制重建裁剪编辑器
    });
  }

  void _reset() {
    setState(() {
      _cropRect = const CropRect();
      _cropGen++; // 强制重建裁剪编辑器
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('框选裁剪区域'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _selectAll,
            child: const Text('全选', style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: _reset,
            child: const Text('重置', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Column(
        children: [
          // 图片裁剪预览区
          Expanded(
            child: PageView.builder(
              physics: const NeverScrollableScrollPhysics(),
              controller: _pageController,
              itemCount: widget.images.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.all(4),
                  child: index == 0 ? _buildEditable() : _buildPreview(index),
                );
              },
            ),
          ),
          // 操作提示
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Row(
              children: [
                const Icon(Icons.crop, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                const Text('拖动裁剪框边缘调整大小，拖动框内移动位置',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          // 预览缩略条
          SizedBox(
            height: 72,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: widget.images.length,
              itemBuilder: (context, index) {
                final selected = index == _currentIndex;
                return GestureDetector(
                  onTap: () => _pageController.jumpToPage(index),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected ? Colors.blue.shade700 : Colors.grey.shade300,
                        width: selected ? 3 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.file(
                        File(widget.images[index].path),
                        width: 56, height: 56, fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // 下一步
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前预览：${_current.fileName}  (${_currentIndex + 1}/${widget.images.length})',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    minimumSize: const Size.fromHeight(52),
                    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () async {
                    if (!_cropRect.valid) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('请先框选有效的裁剪区域')),
                      );
                      return;
                    }
                    await AppSettings.saveCropRect(_cropRect);
                    if (!mounted) return;
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => RenamePage(
                        images: widget.images,
                        cropRect: _cropRect,
                      ),
                    ));
                  },
                  child: const Text('下一步：设置命名规则'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 第一张图：可交互裁剪编辑器
  Widget _buildEditable() {
    final bytes = _displayBytes;
    final size = _imageSize;
    if (bytes == null || size == null || !_imageReady) {
      return const Center(child: CircularProgressIndicator());
    }
    return CropEditor(
      key: ValueKey('crop_editor_$_cropGen'),
      imageBytes: bytes,
      imageSize: Size(size.$1.toDouble(), size.$2.toDouble()),
      initialRect: _cropRect,
      onChanged: (r) {
        if (mounted) setState(() => _cropRect = r);
      },
    );
  }

  /// 其余图片：只读预览（显示同一裁剪框位置）
  Widget _buildPreview(int index) {
    return _ReadOnlyCropPreview(
      imagePath: widget.images[index].path,
      rect: _cropRect,
    );
  }
}

/// 只读预览：显示图片 + 裁剪框遮罩（无任何手势）
/// 直接显示原图（截图方向正确），画框尺寸用 Flutter 解码后的实际尺寸
class _ReadOnlyCropPreview extends StatefulWidget {
  final String imagePath;
  final CropRect rect;

  const _ReadOnlyCropPreview({required this.imagePath, required this.rect});

  @override
  State<_ReadOnlyCropPreview> createState() => _ReadOnlyCropPreviewState();
}

class _ReadOnlyCropPreviewState extends State<_ReadOnlyCropPreview> {
  Size? _imgSize;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    // Flutter 解码尺寸，与 Image.file 显示完全一致
    _stream = FileImage(File(widget.imagePath))
        .resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() {
        _imgSize = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        );
      });
    });
    _stream!.addListener(_listener!);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Size(constraints.maxWidth, constraints.maxHeight);
        Rect? display;
        final s = _imgSize;
        if (s != null && s.width > 0 && s.height > 0) {
          final scale = math.min(box.width / s.width, box.height / s.height);
          final w = s.width * scale;
          final h = s.height * scale;
          display = Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(File(widget.imagePath), fit: BoxFit.contain),
                if (display != null)
                  CustomPaint(
                    painter: _PreviewPainter(display: display, rect: widget.rect),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PreviewPainter extends CustomPainter {
  final Rect display;
  final CropRect rect;

  _PreviewPainter({required this.display, required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(
      display.left + rect.left * display.width,
      display.top + rect.top * display.height,
      display.left + rect.right * display.width,
      display.top + rect.bottom * display.height,
    );
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(r);
    canvas.drawPath(mask, Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill);
    canvas.drawRect(r, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) =>
      old.display != display || old.rect != rect;
}
