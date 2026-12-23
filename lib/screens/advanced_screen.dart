import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../widgets/advanced_disclaimer_card.dart';
import '../widgets/common.dart';

/// 我的 → 高级功能：隐藏的高级工具入口。
class AdvancedScreen extends StatefulWidget {
  const AdvancedScreen({super.key});

  @override
  State<AdvancedScreen> createState() => _AdvancedScreenState();
}

class _AdvancedScreenState extends State<AdvancedScreen> {
  Future<void> _openWatermarkEdit() async {
    final controller = AppScope.read(context);
    if (!controller.advancedEnabled) {
      await controller.setAdvancedEnabled(true);
    }
    if (!mounted) return;
    Navigator.of(context).pushNamed('/watermark-edit');
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: '高级功能',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AdvancedDisclaimerCard(),
                  const SizedBox(height: 22),
                  const Text(
                    '工具',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.1,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 9),
                  AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      children: [
                        _AdvancedEntry(
                          icon: Icons.edit_note,
                          title: '水印编辑',
                          subtitle: '编辑下一次拍摄的水印文字',
                          onTap: _openWatermarkEdit,
                        ),
                        const AppDivider(),
                        _AdvancedEntry(
                          icon: Icons.add_photo_alternate_outlined,
                          title: '图片水印添加',
                          subtitle: '选择图片，裁剪并添加水印',
                          onTap: () => Navigator.of(
                            context,
                          ).pushNamed('/image-watermark'),
                        ),
                        const AppDivider(),
                        _AdvancedEntry(
                          icon: Icons.video_library_outlined,
                          title: '视频水印添加',
                          subtitle: '选择视频，裁剪并添加水印',
                          onTap: () => Navigator.of(
                            context,
                          ).pushNamed('/video-watermark'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '水印编辑只影响下一次拍摄；图片/视频水印生成只保存你选择的那一份媒体，不会改动原文件。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdvancedEntry extends StatelessWidget {
  const _AdvancedEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title，$subtitle',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: HapticService.wrap(onTap),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  border: Border.all(color: AppColors.line),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: AppColors.text),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 17, color: AppColors.faint),
            ],
          ),
        ),
      ),
    );
  }
}
