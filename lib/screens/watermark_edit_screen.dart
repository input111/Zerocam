import 'dart:async';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/watermark_overrides_form.dart';

/// 我的 → 高级功能 → 水印编辑。
///
/// 只编辑下一次拍摄的水印文字；取景页没有任何入口。
class WatermarkEditScreen extends StatefulWidget {
  const WatermarkEditScreen({super.key});

  @override
  State<WatermarkEditScreen> createState() => _WatermarkEditScreenState();
}

class _WatermarkEditScreenState extends State<WatermarkEditScreen> {
  Future<void> _goShoot() async {
    final controller = AppScope.read(context);
    if (!controller.advancedEnabled) {
      await controller.setAdvancedEnabled(true);
    }
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/camera', (route) => false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = AppScope.read(context);
      if (!controller.advancedEnabled) {
        unawaited(controller.setAdvancedEnabled(true));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: '水印编辑',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '本次拍摄的水印文字',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '修改只作用于下一次拍摄，不会写入模板；生成的照片和视频不会额外标注。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 14),
                  WatermarkOverridesForm(
                    controller: controller,
                    enabled: controller.advancedEnabled,
                  ),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.bg,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: AppButton(
                label: '去拍摄',
                icon: Icons.arrow_forward,
                iconAfter: true,
                block: true,
                onPressed: _goShoot,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
