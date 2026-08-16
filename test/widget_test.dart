// 基础冒烟测试：应用能正常构建
import 'package:flutter_test/flutter_test.dart';

import 'package:crop_app/main.dart';

void main() {
  testWidgets('App builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const CropApp());
    expect(find.text('批量裁剪与重命名'), findsOneWidget);
  });
}
