import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;

import '../models/selected_image.dart';
import '../services/app_settings.dart';
import '../services/image_processor.dart';
import '../services/save_service.dart';
import '../models/crop_rect.dart';

/// 第四步：批量处理（裁剪/仅重命名 + 保存）
class ProcessPage extends StatefulWidget {
  final List<SelectedImage> images;
  final CropRect? cropRect;
  final List<String> names;
  final bool onlyRename;

  const ProcessPage({
    super.key,
    required this.images,
    this.cropRect,
    required this.names,
    this.onlyRename = false,
  });

  @override
  State<ProcessPage> createState() => _ProcessPageState();
}

class _ProcessPageState extends State<ProcessPage> {
  int _done = 0;
  int _success = 0;
  int _failed = 0;
  int _skipped = 0;
  bool _finished = false;
  bool _cancelled = false;
  String _currentFile = '';
  final List<CropResult> _results = [];
  late OutputSettings _settings = const OutputSettings();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _settings = await AppSettings.loadOutputSettings();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    // "每次询问"模式：先弹目录选择，拿到本次保存的目标目录
    String? targetDir;
    if (_settings.saveLocation == 'ask') {
      try {
        final dir = await FilePicker.platform.getDirectoryPath(
          dialogTitle: '选择保存位置',
        );
        if (dir != null && dir.isNotEmpty) {
          targetDir = dir;
        }
      } catch (_) {
        // 取消或失败则回退默认文件夹
      }
    }

    setState(() {
      _done = 0;
      _success = 0;
      _failed = 0;
      _skipped = 0;
      _results.clear();
    });

    for (var i = 0; i < widget.images.length; i++) {
      if (!mounted || _cancelled) return;
      final image = widget.images[i];
      final name = widget.names[i];
      setState(() => _currentFile = '${i + 1}/${widget.images.length}  ${image.fileName}');

      try {
        final isVideo = image.isVideo;
        final ext = _settings.extensionFor(image.extension);
        final mime = _settings.mimeTypeFor(ext);
        final fileName = '$name.$ext';

        final Uint8List outBytes;
        if (widget.onlyRename) {
          if (isVideo || _settings.outputFormat == 'original') {
            // 视频或"跟随原图"：直接复制原文件字节（零质量损失、不动图不丢）
            outBytes = await File(image.path).readAsBytes();
          } else {
            // 仅重命名但设置了目标格式：需要重编码（仅图片）
            final fileBytes = await File(image.path).readAsBytes();
            final decoded = img.decodeImage(fileBytes);
            if (decoded == null) throw Exception('无法解码图片');
            outBytes = ImageProcessor.cropAndEncode(
              decoded: decoded,
              cropX: 0,
              cropY: 0,
              cropWidth: decoded.width,
              cropHeight: decoded.height,
              imageExt: ext,
              settings: _settings,
            );
          }
        } else {
          final cropRect = widget.cropRect;
          if (cropRect == null) throw Exception('缺少裁剪区域');
          final fileBytes = await File(image.path).readAsBytes();
          final decoded = img.decodeImage(fileBytes);
          if (decoded == null) throw Exception('无法解码图片');
          final w = decoded.width;
          final h = decoded.height;
          final cropX = (cropRect.left * w).round();
          final cropY = (cropRect.top * h).round();
          final cropWidth = (cropRect.width * w).round();
          final cropHeight = (cropRect.height * h).round();
          outBytes = ImageProcessor.cropAndEncode(
            decoded: decoded,
            cropX: cropX,
            cropY: cropY,
            cropWidth: cropWidth,
            cropHeight: cropHeight,
            imageExt: ext,
            settings: _settings,
          );
        }

        final path = await SaveService.saveImage(
          bytes: outBytes,
          fileName: fileName,
          mimeType: mime,
          isVideo: isVideo,
          folderName: _settings.folderName,
          targetDir: targetDir,
          conflictStrategy: _settings.conflictStrategy,
        );

        setState(() {
          if (path == '__SKIPPED__') {
            _skipped++;
            _results.add(CropResult(
              path: '',
              newName: fileName,
              originalName: image.fileName,
              success: false,
              skipped: true,
              error: '重名，已跳过',
            ));
          } else {
            _success++;
            _results.add(CropResult(
              path: path,
              newName: fileName,
              originalName: image.fileName,
              success: true,
            ));
          }
        });
      } catch (e) {
        setState(() {
          _failed++;
          _results.add(CropResult(
            path: '',
            newName: name,
            originalName: image.fileName,
            success: false,
            error: e.toString(),
          ));
        });
      } finally {
        if (mounted) setState(() => _done++);
      }
    }

    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmCancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_finished ? '处理完成' : '正在处理...'),
          backgroundColor: Colors.blue.shade700,
          foregroundColor: Colors.white,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '返回',
            onPressed: _finished
                ? () => Navigator.of(context).pop()
                : _confirmCancel,
          ),
        ),
        body: _finished ? _buildResult() : _buildProgress(),
      ),
    );
  }

  void _confirmCancel() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('取消处理？'),
        content: const Text('当前正在处理中，取消后已保存的图片不受影响。确定要返回吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('继续处理'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (mounted) {
                setState(() => _cancelled = true);
                Navigator.of(context).pop();
              }
            },
            child: const Text('取消并返回'),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    final total = widget.images.length;
    final pct = total == 0 ? 0.0 : _done / total;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.crop_rotate, size: 72, color: Colors.blue.shade200),
          const SizedBox(height: 24),
          LinearProgressIndicator(
            value: pct,
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
          ),
          const SizedBox(height: 16),
          Text(
            '${(_done / (total == 0 ? 1 : total) * 100).toStringAsFixed(0)}%',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            '$_done / $total 张',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Text(
            _currentFile,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              Icon(
                _failed == 0 && _skipped == 0
                    ? Icons.check_circle
                    : (_success > 0 ? Icons.warning_amber_rounded : Icons.error),
                size: 56,
                color: (_failed == 0 && _skipped == 0)
                    ? Colors.green
                    : (_success > 0 ? Colors.orange : Colors.red),
              ),
              const SizedBox(height: 8),
              Text(
                _failed == 0 && _skipped == 0
                    ? '全部处理成功！'
                    : '成功 $_success 张，失败 $_failed 张${_skipped > 0 ? '，跳过 $_skipped 张' : ''}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '已保存到手机相册「${_settings.folderName}」文件夹',
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _results.length,
            itemBuilder: (context, index) {
              final r = _results[index];
              return ListTile(
                dense: true,
                leading: Icon(
                  r.success ? Icons.check_circle
                      : r.skipped ? Icons.skip_next
                      : Icons.cancel,
                  color: r.success ? Colors.green
                      : r.skipped ? Colors.orange
                      : Colors.red,
                ),
                title: Text(r.newName, style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  r.success
                      ? r.path
                      : (r.error ?? '失败'),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 打开相册
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(140, 52),
                    textStyle: const TextStyle(fontSize: 15),
                  ),
                  onPressed: () async {
                    try {
                      await SaveService.openAlbum(_settings.folderName);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('打开相册失败: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.photo_library),
                  label: const Text('打开相册'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      minimumSize: const Size.fromHeight(52),
                      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    child: const Text('完成'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
