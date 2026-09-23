import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/selected_image.dart';
import '../services/app_settings.dart';
import '../services/rename_service.dart';
import '../models/crop_rect.dart';
import 'process_page.dart';

/// 第三步：设置自定义命名模板，预览文件名
/// [cropRect] 为 null 表示仅重命名模式（不裁剪）
class RenamePage extends StatefulWidget {
  final List<SelectedImage> images;
  final CropRect? cropRect;
  final bool onlyRename;

  const RenamePage({
    super.key,
    required this.images,
    this.cropRect,
    this.onlyRename = false,
  });

  @override
  State<RenamePage> createState() => _RenamePageState();
}

class _RenamePageState extends State<RenamePage> {
  final TextEditingController _templateController =
      TextEditingController(text: 'IMG_{date}_{seq}');
  final TextEditingController _prefixController =
      TextEditingController(text: 'IMG');
  final TextEditingController _startSeqController =
      TextEditingController(text: '1');
  String _dateStr = DateFormat('yyyyMMdd').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _restoreSettings();
  }

  /// 恢复上次的命名模板
  Future<void> _restoreSettings() async {
    final saved = await AppSettings.loadRenameSettings();
    if (saved == null || !mounted) return;
    setState(() {
      _templateController.text = saved.template;
      _prefixController.text = saved.prefix;
      _startSeqController.text = saved.startSeq.toString();
    });
  }

  List<String> get _previewNames {
    return RenameService.previewNames(
      template: _templateController.text,
      prefix: _prefixController.text,
      startSeq: int.tryParse(_startSeqController.text) ?? 1,
      originalNames: widget.images.map((e) => e.nameWithoutExt).toList(),
      dateStr: _dateStr,
      seqDigits: 3,
    );
  }

  String get _previewError {
    final err = RenameService.validateTemplate(_templateController.text);
    if (err != null) return err;
    // 检查序号是否会重名
    final names = _previewNames;
    if (names.toSet().length != names.length) {
      return '注意：当前模板生成的某些文件名相同，请调整模板或起始序号';
    }
    return '';
  }

  @override
  void dispose() {
    _templateController.dispose();
    _prefixController.dispose();
    _startSeqController.dispose();
    super.dispose();
  }

  void _applyVariable(String v) {
    final text = _templateController.text;
    final sel = _templateController.selection;
    final newText = text.replaceRange(sel.start, sel.end, v);
    _templateController.text = newText;
    _templateController.selection = TextSelection.collapsed(offset: newText.length);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.onlyRename ? '设置命名规则（仅重命名）' : '设置命名规则'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 模板输入
          const Text('命名模板', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _templateController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'IMG_{date}_{seq}',
              border: const OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 12),
          // 变量按钮
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _variableChip('{prefix}', '前缀'),
              _variableChip('{seq}', '序号'),
              _variableChip('{seq:4}', '4位序号'),
              _variableChip('{date}', '日期'),
              _variableChip('{original}', '原名'),
            ],
          ),
          const SizedBox(height: 20),
          // 前缀
          const Text('前缀（可选）', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _prefixController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'IMG',
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          // 起始序号
          const Text('起始序号', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _startSeqController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: '1',
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          // 日期
          Row(
            children: [
              const Text('日期变量取值：', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() => _dateStr = DateFormat('yyyyMMdd').format(picked));
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_dateStr, style: const TextStyle(fontSize: 14)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // 预览
          Row(
            children: [
              const Text('文件名预览', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('共 ${widget.images.length} 个文件', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
          const SizedBox(height: 8),
          if (_previewError.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_previewError, style: TextStyle(fontSize: 12, color: Colors.orange.shade900)),
                  ),
                ],
              ),
            ),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                for (var i = 0; i < widget.images.length && i < 5; i++)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      widget.images[i].isVideo
                          ? Icons.videocam
                          : Icons.image_outlined,
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                    title: Text(
                      '${_previewNames[i]}.${widget.images[i].extension}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      '← ${widget.images[i].fileName}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (widget.images.length > 5)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('... 其余 ${widget.images.length - 5} 个文件依次命名',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            onPressed: () async {
              final err = _previewError;
              if (err.isNotEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err), backgroundColor: Colors.orange.shade700),
                );
                return;
              }
              // 记忆本次命名模板
              await AppSettings.saveRenameSettings(
                template: _templateController.text,
                prefix: _prefixController.text,
                startSeq: int.tryParse(_startSeqController.text) ?? 1,
              );
              if (!mounted) return;
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ProcessPage(
                  images: widget.images,
                  cropRect: widget.cropRect,
                  names: _previewNames,
                  onlyRename: widget.onlyRename,
                ),
              ));
            },
            child: Text(widget.onlyRename ? '开始重命名' : '开始处理'),
          ),
          const SizedBox(height: 8),
          Text(
            widget.onlyRename ? '原图不会被修改，重命名后的副本将保存到手机相册「裁剪输出」文件夹' : '原图不会被修改，处理后的图片将保存到手机相册「裁剪输出」文件夹',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _variableChip(String variable, String label) {
    return ActionChip(
      avatar: const Icon(Icons.add, size: 16),
      label: Text('$label $variable', style: const TextStyle(fontSize: 12)),
      onPressed: () => _applyVariable(variable),
    );
  }
}
