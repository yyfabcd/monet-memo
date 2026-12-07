import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:memo_app/data/memo_database.dart';
import 'package:memo_app/main.dart';
import 'package:memo_app/state/memo_controller.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android 真机 v2 验证：新建 -> 滑动至未分类染色归档 -> 滑动至全部并纵向追加进展', (
    WidgetTester tester,
  ) async {
    final db = await MemoDatabase.instance();
    final controller = MemoController(db);
    await controller.refresh();

    // 备份测试前已有真实用户数据，测试完无损还原
    final preTestBackup = await controller.getRawBackupJson();

    await tester.pumpWidget(MemoApp(controller: controller));
    await tester.pumpAndSettle();

    // 1. 新建页输入并保存
    await tester.enterText(find.byType(TextField).first, '真机 v2 滑动与追记测试');
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    // 2. 左滑进入「未分类」页并点选第一个莫奈分类色块
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    final firstCatName = controller.categories.first.name;
    await tester.tap(find.text(firstCatName).first);
    await tester.pumpAndSettle();

    // 3. 左滑进入「全部」页，点开笔记并追加进展
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('真机 v2 滑动与追记测试').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '第一条纵向进展记录');
    await tester.pumpAndSettle();
    await tester.tap(find.text('追加'));
    await tester.pumpAndSettle();
    expect(find.text('第一条纵向进展记录'), findsOneWidget);

    // 还原测试前的用户真实数据
    await controller.importRawBackupJson(preTestBackup, replaceAll: true);
    await tester.pumpAndSettle();
  });
}
