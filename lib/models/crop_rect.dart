/// 相对裁剪框（坐标均为 0~1，相对图片显示区域）
/// 纯数据模型，不依赖任何 UI 组件
class CropRect {
  final double left, top, right, bottom;

  const CropRect({
    this.left = 0.1,
    this.top = 0.1,
    this.right = 0.9,
    this.bottom = 0.9,
  });

  CropRect copyWith({double? left, double? top, double? right, double? bottom}) {
    return CropRect(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
    );
  }

  double get width => right - left;
  double get height => bottom - top;
  bool get valid => width > 0.02 && height > 0.02;
}
