import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_template.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// 打开取景页的水印设置。这里只保留显示字段开关和备注输入；
/// 手动改经纬度/地址等“水印编辑”入口只存在于“我的 → 高级功能”。
Future<void> showWatermarkSettingsSheet(
  BuildContext context,
  AppController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x7018181B),
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      final maxHeight = media.size.height * 0.86;
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: WatermarkSettingsSheet(controller: controller),
        ),
      );
    },
  );
}

class WatermarkSettingsSheet extends StatelessWidget {
  const WatermarkSettingsSheet({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final active = controller.active;
        final isYuanDao = active.definition.isYuanDao;
        final fields = active.fields;
        final remarkVisible = fields[FieldKey.remark] == true;
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadii.md),
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x2418181B),
                blurRadius: 28,
                offset: Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '水印设置',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.close,
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '点击水印信息区即可再次打开这里。字段开关立即生效。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Text(
                        '显示字段',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${fieldCount(fields)} / ${kFieldOrder.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      children: [
                        for (
                          var index = 0;
                          index < kFieldOrder.length;
                          index++
                        ) ...[
                          _FieldToggleRow(
                            label: fieldLabel(
                              kFieldOrder[index],
                              isYuanDao: isYuanDao,
                            ),
                            value: fields[kFieldOrder[index]] == true,
                            onChanged: (value) {
                              final next = Map<FieldKey, bool>.from(fields);
                              next[kFieldOrder[index]] = value;
                              controller.updateActiveFields(next);
                            },
                          ),
                          if (index < kFieldOrder.length - 1)
                            const AppDivider(),
                          if (kFieldOrder[index] == FieldKey.remark &&
                              remarkVisible)
                            _RemarkField(
                              key: ValueKey('remark-${active.templateId}'),
                              controller: controller,
                            ),
                        ],
                      ],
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
}

/// 备注开关打开后，直接在“水印设置”里填写当前模板的备注文字。
class _RemarkField extends StatefulWidget {
  const _RemarkField({super.key, required this.controller});

  final AppController controller;

  @override
  State<_RemarkField> createState() => _RemarkFieldState();
}

class _RemarkFieldState extends State<_RemarkField> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: widget.controller
          .contentFor(widget.controller.active.templateId)
          .remark,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: TextField(
        controller: _text,
        maxLength: 60,
        minLines: 1,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        style: const TextStyle(fontSize: 14, color: AppColors.text),
        decoration: const InputDecoration(
          hintText: '填写备注（写入水印）',
          counterText: '',
        ),
        onChanged: (value) {
          unawaited(widget.controller.updateActiveContent(remark: value));
        },
      ),
    );
  }
}

class _FieldToggleRow extends StatelessWidget {
  const _FieldToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.only(left: 14, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 14, color: AppColors.text),
              ),
            ),
            AppSwitch(value: value, semanticLabel: label, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
