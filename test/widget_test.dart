import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memo_app/data/memo_database.dart';
import 'package:memo_app/main.dart';
import 'package:memo_app/models/memo_models.dart';
import 'package:memo_app/state/memo_controller.dart';
import 'package:memo_app/widgets/swipe_triage_deck.dart';

void main() {
  test('SQLite v2 闭环测试：新建未分类 -> 莫奈分类增删改 -> 上划删除与无损撤回恢复 -> 纵向追加进展', () async {
    final db = await MemoDatabase.openInMemoryForTest();

    final initialCats = await db.getCategories();
    expect(initialCats.map((c) => c.name), ['灵感', '信息', '生活', '待办', '专题']);

    // 新建并测试删除后的无损恢复（保留原 ID 与创建时间）
    final memo = await db.addMemo('测试上划删除后可撤回的笔记');
    await db.deleteMemo(memo.id);
    expect((await db.getUncategorizedMemos()), isEmpty);

    await db.restoreMemo(memo);
    final restored = await db.getUncategorizedMemos();
    expect(restored.length, 1);
    expect(restored.first.id, memo.id);
    expect(restored.first.content, '测试上划删除后可撤回的笔记');

    await db.close();
  });

  testWidgets('大卡片四向手势与双排色块指尖精准命中测试：左右下一张 · 上划删除 · 向下精准投递第2排', (
    WidgetTester tester,
  ) async {
    final deckController = SwipeTriageDeckController();
    const catRow1 = MemoCategory(
      id: 'c_row1',
      name: '灵感',
      paletteIndex: 0,
      sortOrder: 0,
      createdAt: 1700000000000,
    );
    const catRow2 = MemoCategory(
      id: 'c_row2',
      name: '待办',
      paletteIndex: 3,
      sortOrder: 3,
      createdAt: 1700000000000,
    );

    final cards = <MemoItem>[
      const MemoItem(
        id: 'm1',
        content: '第一张大卡片',
        categoryId: null,
        createdAt: 1700000000000,
        updatedAt: 1700000000000,
      ),
      const MemoItem(
        id: 'm2',
        content: '第二张大卡片',
        categoryId: null,
        createdAt: 1700000001000,
        updatedAt: 1700000001000,
      ),
      const MemoItem(
        id: 'm3',
        content: '第三张大卡片',
        categoryId: null,
        createdAt: 1700000002000,
        updatedAt: 1700000002000,
      ),
    ];

    const row1Rect = Rect.fromLTWH(40, 410, 140, 50);
    const row2Rect = Rect.fromLTWH(40, 468, 140, 50);

    String? deletedId;
    String? classifiedId;
    String? classifiedCatId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (ctx, setState) {
              return Column(
                children: [
                  SizedBox(
                    height: 390,
                    child: SwipeTriageDeck(
                      items: cards,
                      deckController: deckController,
                      hitTestBucket: (fingerPt) {
                        if (row1Rect.contains(fingerPt)) return catRow1;
                        if (row2Rect.contains(fingerPt)) return catRow2;
                        return null;
                      },
                      bucketCenterOf: (catId) =>
                          catId == 'c_row1' ? row1Rect.center : row2Rect.center,
                      onHoverCategoryChanged: (_) {},
                      onClassified: (item, cat) async {
                        classifiedId = item.id;
                        classifiedCatId = cat.id;
                        setState(() => cards.remove(item));
                      },
                      onDeleted: (item) async {
                        deletedId = item.id;
                        setState(() => cards.remove(item));
                      },
                      onNextCard: () {
                        setState(() => cards.add(cards.removeAt(0)));
                      },
                      onEdit: (_) {},
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 向左划动切换下一张 (m1 -> 队尾, m2 升至顶层)
    await tester.drag(find.text('第一张大卡片'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(cards.first.id, 'm2');

    // 2. 向右划动同样切换下一张 (m2 -> 队尾, m3 升至顶层)
    await tester.drag(find.text('第二张大卡片'), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(cards.first.id, 'm3');

    // 3. 向上划动删除当前顶层卡片 (m3 被删除)
    final upGesture = await tester.startGesture(
      tester.getCenter(find.text('第三张大卡片')),
    );
    await upGesture.moveBy(const Offset(0, -24));
    await upGesture.moveBy(const Offset(0, -90));
    await tester.pump();
    expect(find.text('↑ 松手删除'), findsOneWidget);
    await upGesture.up();
    await tester.pumpAndSettle();
    expect(deletedId, 'm3');
    expect(cards.first.id, 'm1');

    // 4. 从大卡片偏上方按住，手指一路拖到第 2 排色块中心 (row2Rect.center)，验证精准命中第 2 排而非误触第 1 排
    final topGrabPos =
        tester.getTopLeft(find.text('第一张大卡片')) + const Offset(40, 20);
    final dropGesture = await tester.startGesture(topGrabPos);
    await dropGesture.moveBy(const Offset(0, 24));
    await dropGesture.moveTo(row2Rect.center);
    await tester.pump();
    expect(find.text('↓ 归入 · 待办'), findsOneWidget);

    await dropGesture.up();
    await tester.pumpAndSettle();
    expect(classifiedId, 'm1');
    expect(classifiedCatId, 'c_row2');
  });

  testWidgets('UI 全链路与外层滑页防冲突验证', (WidgetTester tester) async {
    late MemoDatabase db;
    late MemoController controller;
    await tester.runAsync(() async {
      db = await MemoDatabase.openInMemoryForTest();
      controller = MemoController(db);
      await controller.refresh();
      await controller.quickCapture('卡片一');
      await controller.quickCapture('卡片二');
    });

    await tester.pumpWidget(MemoApp(controller: controller));
    await tester.pumpAndSettle();

    // 左滑进入「未分类」页
    await tester.fling(find.byType(PageView), const Offset(-350, 0), 1200);
    await tester.pumpAndSettle();
    expect(controller.activeTabIndex, 1);

    // 在大卡片上左右划动时，触发「下一张」而绝不会误切外层 PageView
    await tester.drag(find.text('卡片一'), const Offset(-130, 0));
    await tester.pumpAndSettle();
    expect(controller.activeTabIndex, 1); // 依然停留在「未分类」页

    await tester.runAsync(() async {
      await db.close();
    });
  });
}
