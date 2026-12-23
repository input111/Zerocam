import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/advanced_disclaimer_card.dart';
import '../widgets/common.dart';
import '../widgets/watermark_overrides_form.dart';

/// 我的 → 高级功能：免责声明、开关，以及直接显示的水印编辑表单。
class AdvancedScreen extends StatefulWidget {
  const AdvancedScreen({super.key});

  @override
  State<AdvancedScreen> createState() => _AdvancedScreenState();
}

class _AdvancedScreenState extends State<AdvancedScreen> {
  int _formEpoch = 0;

  Future<void> _toggleAdvanced(AppController controller, bool value) async {
    await controller.setAdvancedEnabled(value);
    if (!mounted) return;
    setState(() => _formEpoch++);
  }

  Future<void> _goShoot() async {
    final controller = AppScope.read(context);
    if (!controller.advancedEnabled) {
      await controller.setAdvancedEnabled(true);
    }
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/camera', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final enabled = controller.advancedEnabled;
    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: '高级功能',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AdvancedDisclaimerCard(),
                  const SizedBox(height: 14),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '启用水印编辑',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '开启后可在这里填写本次水印编辑内容；取景页不会新增入口，拍摄界面与主页保持一致。',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AppSwitch(
                          value: enabled,
                          semanticLabel: '启用水印编辑',
                          onChanged: (value) =>
                              _toggleAdvanced(controller, value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        '水印编辑',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '仅本次拍摄生效',
                        style: TextStyle(
                          fontSize: 12,
                          color: enabled ? AppColors.accent : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                    key: ValueKey('advanced-form-$_formEpoch'),
                    controller: controller,
                    enabled: enabled,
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
                label: enabled ? '去拍摄' : '开启并去拍摄',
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
