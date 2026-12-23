import 'package:flutter/material.dart';

import '../models/app_template.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// 图片/视频水印生成页的模板选择弹层。
Future<String?> showTemplatePickerSheet(
  BuildContext context, {
  required String selectedId,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x6618181B),
    builder: (context) {
      return FractionallySizedBox(
        heightFactor: 0.78,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '选择模板',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.close,
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '选择后仍可在下方修改标题和文字内容',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.line),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: kTemplates.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppColors.line),
                    itemBuilder: (context, index) {
                      final template = kTemplates[index];
                      final selected = template.id == selectedId;
                      return InkWell(
                        onTap: HapticService.wrap(
                          () => Navigator.of(context).pop(template.id),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 9, 16, 9),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.asset(
                                  template.photoAsset,
                                  width: 46,
                                  height: 46,
                                  fit: BoxFit.cover,
                                  cacheWidth: 138,
                                  errorBuilder: (_, _, _) => const ColoredBox(
                                    color: AppColors.photoBackdrop,
                                    child: SizedBox(width: 46, height: 46),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      template.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${template.metaLabel} · '
                                      '${fieldCount(template.defaultFields)} 个字段',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
