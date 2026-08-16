import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

import '../models/crop_rect.dart';

/// 裁剪编辑器组件：封装成熟开源库 crop_your_image
///
/// 职责边界：
/// - 只负责「显示图片 + 裁剪框交互」
/// - 对外只暴露相对坐标（0~1）的裁剪框，不关心图片来源/格式
/// - 图片固定 contain 显示全貌，用户拖动裁剪框调整（interactive: false）
///
/// [imageBytes] 原始图片字节（直接交给库显示）
/// [imageSize] 图片实际像素尺寸（用于把库返回的像素坐标换算成相对坐标）
class CropEditor extends StatefulWidget {
  final Uint8List imageBytes;
  final Size imageSize; // 图片像素尺寸（宽, 高）
  final CropRect? initialRect; // 记忆的初始裁剪框（相对坐标）
  final double? aspectRatio; // null = 自由比例
  final ValueChanged<CropRect> onChanged;

  const CropEditor({
    super.key,
    required this.imageBytes,
    required this.imageSize,
    required this.onChanged,
    this.initialRect,
    this.aspectRatio,
  });

  @override
  State<CropEditor> createState() => _CropEditorState();
}

class _CropEditorState extends State<CropEditor> {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Crop(
        image: widget.imageBytes,
        // 我们只取裁剪框坐标，不在这里实际裁剪
        onCropped: (_) {},
        // 关闭缩放：图片固定 contain 显示全貌，用户直接拖动裁剪框调整
        interactive: false,
        aspectRatio: widget.aspectRatio,
        initialRectBuilder: InitialRectBuilder.withBuilder(
          (viewportRect, imageRect) {
            // imageRect = 图片在视口中的显示区域
            // 初始框按相对坐标定位到图片显示区域上
            final r = widget.initialRect ?? const CropRect();
            return Rect.fromLTWH(
              imageRect.left + r.left * imageRect.width,
              imageRect.top + r.top * imageRect.height,
              r.width * imageRect.width,
              r.height * imageRect.height,
            );
          },
        ),
        onMoved: (viewportCropRect, imageBasedRect) {
          // imageBasedRect = 裁剪框在图片像素坐标系中的位置（库已算好）
          // 直接除以图片像素尺寸 → 0~1 相对坐标
          final w = widget.imageSize.width;
          final h = widget.imageSize.height;
          if (w <= 0 || h <= 0) return;
          widget.onChanged(CropRect(
            left: (imageBasedRect.left / w).clamp(0.0, 1.0),
            top: (imageBasedRect.top / h).clamp(0.0, 1.0),
            right: (imageBasedRect.right / w).clamp(0.0, 1.0),
            bottom: (imageBasedRect.bottom / h).clamp(0.0, 1.0),
          ));
        },
        // 四角加粗 L 形角标
        cornerDotBuilder: (size, alignment) =>
            _CornerHandle(size: Size.square(size), alignment: alignment),
        maskColor: Colors.black.withValues(alpha: 0.55),
        baseColor: Colors.black,
        radius: 2,
      ),
    );
  }
}

/// 四角加粗 L 形角标（┌ ┐ └ ┘）
class _CornerHandle extends StatelessWidget {
  final Size size;
  final EdgeAlignment alignment;

  const _CornerHandle({required this.size, required this.alignment});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: size,
      painter: _CornerHandlePainter(alignment: alignment),
    );
  }
}

class _CornerHandlePainter extends CustomPainter {
  final EdgeAlignment alignment;

  _CornerHandlePainter({required this.alignment});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final len = math.max(size.width, size.height);

    switch (alignment) {
      case EdgeAlignment.topLeft:
        canvas.drawLine(Offset(0, 0), Offset(len, 0), paint);
        canvas.drawLine(Offset(0, 0), Offset(0, len), paint);
        break;
      case EdgeAlignment.topRight:
        canvas.drawLine(Offset(size.width, 0),
            Offset(size.width - len, 0), paint);
        canvas.drawLine(Offset(size.width, 0),
            Offset(size.width, len), paint);
        break;
      case EdgeAlignment.bottomLeft:
        canvas.drawLine(Offset(0, size.height),
            Offset(len, size.height), paint);
        canvas.drawLine(Offset(0, size.height),
            Offset(0, size.height - len), paint);
        break;
      case EdgeAlignment.bottomRight:
        canvas.drawLine(Offset(size.width, size.height),
            Offset(size.width - len, size.height), paint);
        canvas.drawLine(Offset(size.width, size.height),
            Offset(size.width, size.height - len), paint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _CornerHandlePainter old) =>
      old.alignment != alignment;
}
