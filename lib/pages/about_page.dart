import 'package:flutter/material.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('关于'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.crop_rotate, size: 80, color: Colors.blue.shade700),
              const SizedBox(height: 16),
              const Text(
                '批量裁剪与重命名',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '版本 1.2.0',
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 32),
              const Text(
                '一款批量图片裁剪与重命名工具\n'
                '• 可视化框选裁剪区域，支持等比锁定\n'
                '• 自定义模板批量重命名\n'
                '• 支持 JPG / PNG / WebP 格式\n'
                '• 原图不被修改，处理结果另存为新文件\n'
                '• 重名冲突自动处理',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
