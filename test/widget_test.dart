import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memo_app/data/memo_database.dart';
import 'package:memo_app/main.dart';
import 'package:memo_app/state/memo_controller.dart';

void main() {
  test('SQLite v2 闭环测试：新建未分类 -> 莫奈分类增删改 -> 单条笔记纵向追加进展 -> JSON 备份恢复', () async {
    final db = await MemoDatabase.openInMemoryForTest();

    // 1. 默认 5 个通俗分类与自定义新增分类
    final initialCats = await db.getCategories();
    expect(initialCats.map((c) => c.name), ['灵感', '信息', '生活', '待办', '专题']);
    final customCat = await db.addCategory(name: '读书', paletteIndex: 5);
    expect((await db.getCategories()).length, 6);

    // 2. 新建纯文本笔记进入「未分类」
    final memo = await db.addMemo('第一条随手写下的想法');
    expect(memo.isUncategorized, isTrue);
    expect((await db.getUncategorizedMemos()).length, 1);

    // 3. 归入分类，删除分类后安全退回「未分类」防丢
    await db.assignCategory(memo.id, customCat.id);
    expect((await db.getUncategorizedMemos()).length, 0);
    await db.deleteCategory(customCat.id);
    expect((await db.getUncategorizedMemos()).length, 1);

    // 4. 单条笔记下方纵向「追加进展」增删改验证
    await db.assignCategory(memo.id, initialCats.first.id);
    final f1 = await db.addFollowup(memoId: memo.id, content: '第一条后续进展');
    await db.addFollowup(memoId: memo.id, content: '第二条深化补充');
    await db.updateFollowup(f1.id, '第一条后续进展（已修改）');

    final followups = await db.getFollowupsForMemo(memo.id);
    expect(followups.length, 2);
    expect(followups.first.content, '第一条后续进展（已修改）');

    // 5. JSON v2 备份导出与恢复验证
    final backupJson = await db.exportBackupJson();
    await db.close();

    final restoredDb = await MemoDatabase.openInMemoryForTest();
    final stats = await restoredDb.importBackupJson(
      backupJson,
      replaceAll: true,
    );
    expect(stats.memosCount, 1);
    expect(stats.followupsCount, 2);
    expect((await restoredDb.getFollowupsForMemo(memo.id)).length, 2);
    await restoredDb.close();
  });

  testWidgets('UI v2 交互测试：新建 · 未分类 · 全部左右滑动 + 染色分拣 + 详情页纵向追加进展', (
    WidgetTester tester,
  ) async {
    late MemoDatabase db;
    late MemoController controller;
    await tester.runAsync(() async {
      db = await MemoDatabase.openInMemoryForTest();
      controller = MemoController(db);
      await controller.refresh();
    });

    await tester.pumpWidget(MemoApp(controller: controller));
    await tester.pumpAndSettle();

    // 1. 检查通俗三栏命名且无多余示例横幅
    expect(find.text('新建'), findsOneWidget);
    expect(find.text('未分类'), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('写点什么…'), findsOneWidget);

    // 新建一条笔记
    await tester.enterText(find.byType(TextField).first, '需要持续推进的新想法');
    await tester.pump();
    await tester.runAsync(() async {
      await controller.quickCapture('需要持续推进的新想法');
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.uncategorizedMemos.length, 1);

    // 2. 手势向左滑动切换到「未分类」页
    await tester.fling(find.byType(PageView), const Offset(-350, 0), 1200);
    await tester.pumpAndSettle();
    expect(controller.activeTabIndex, 1);
    expect(find.text('需要持续推进的新想法'), findsWidgets);

    // 归入「灵感」分类
    await tester.runAsync(() async {
      await controller.classifyMemo(
        controller.uncategorizedMemos.first.id,
        controller.categories.first.id,
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('暂无未分类内容'), findsOneWidget);

    // 3. 继续向左滑动切换到「全部」页，点开笔记并追加一条进展
    await tester.fling(find.byType(PageView), const Offset(-350, 0), 1200);
    await tester.pumpAndSettle();
    expect(controller.activeTabIndex, 2);
    expect(find.text('需要持续推进的新想法'), findsOneWidget);

    await tester.tap(find.text('需要持续推进的新想法'));
    await tester.pumpAndSettle();
    expect(find.text('笔记详情'), findsOneWidget);
    expect(find.text('追加进展'), findsOneWidget);

    await tester.runAsync(() async {
      await controller.addFollowup(
        controller.allMemos.first.id,
        '第二天补充的执行细节',
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('第二天补充的执行细节'), findsOneWidget);

    await tester.runAsync(() async {
      await db.close();
    });
  });
}
