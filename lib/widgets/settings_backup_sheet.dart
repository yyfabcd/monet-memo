import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import 'category_manager_sheet.dart';
import 'motion_widgets.dart';

/// 设置与本地备份弹窗（通俗直白文案与常规图标）
Future<void> showSettingsBackupSheet(
  BuildContext context,
  MemoController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _SettingsBackupSheet(controller: controller),
  );
}

class _SettingsBackupSheet extends StatelessWidget {
  final MemoController controller;

  const _SettingsBackupSheet({required this.controller});

  Future<void> _pasteImportDialog(BuildContext context) async {
    final pasteCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '粘贴备份内容恢复',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: MonetPalette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MonetPalette.divider),
          ),
          child: TextField(
            controller: pasteCtrl,
            maxLines: 7,
            minLines: 4,
            style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: '粘贴备份 JSON 内容…',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: MonetPalette.ink,
              foregroundColor: MonetPalette.canvas,
              elevation: 0,
            ),
            onPressed: () async {
              final raw = pasteCtrl.text.trim();
              if (raw.isEmpty) return;
              Navigator.pop(ctx);
              try {
                final stats = await controller.importRawBackupJson(raw);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      '已恢复 ${stats.memosCount} 条笔记、${stats.followupsCount} 条进展',
                    ),
                  ),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text('导入失败：$e')),
                );
              }
            },
            child: const Text('导入'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '设置与备份',
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: MonetPalette.ink,
              ),
            ),
            const SizedBox(height: 14),

            _buildTile(
              swatch: MonetPalette.of(0),
              icon: Icons.upload_file_outlined,
              title: '导出备份文件',
              subtitle: '生成本地 JSON 备份文件并保存或分享',
              onTap: () async {
                Navigator.pop(context);
                try {
                  await controller.exportBackupToFileAndShare();
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('导出失败：$e')),
                  );
                }
              },
            ),
            const SizedBox(height: 10),

            _buildTile(
              swatch: MonetPalette.of(1),
              icon: Icons.download_outlined,
              title: '导入备份文件',
              subtitle: '选择本地 .json 备份文件恢复数据',
              onTap: () async {
                Navigator.pop(context);
                try {
                  final res = await controller.pickAndImportBackup();
                  if (res != null) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          '导入完成：${res.memosCount} 条笔记、${res.followupsCount} 条进展',
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('导入失败：$e')),
                  );
                }
              },
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MonetPalette.ink,
                      side: const BorderSide(color: MonetPalette.divider),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final raw = await controller.getRawBackupJson();
                      await Clipboard.setData(ClipboardData(text: raw));
                      if (context.mounted) Navigator.pop(context);
                      messenger.showSnackBar(
                        const SnackBar(content: Text('备份内容已复制到剪贴板')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('复制备份', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MonetPalette.ink,
                      side: const BorderSide(color: MonetPalette.divider),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _pasteImportDialog(context);
                    },
                    icon: const Icon(Icons.paste_rounded, size: 16),
                    label: const Text('粘贴恢复', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            _buildTile(
              swatch: MonetPalette.of(4),
              icon: Icons.folder_outlined,
              title: '管理分类',
              subtitle: '新增、重命名或修改分类颜色',
              onTap: () {
                Navigator.pop(context);
                showCategoryManagerSheet(context, controller);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTile({
    required MonetSwatch swatch,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ScaleTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          color: swatch.background,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(icon, color: swatch.foreground, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: swatch.foreground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: swatch.foreground.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: swatch.foreground),
          ],
        ),
      ),
    );
  }
}
