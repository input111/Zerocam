import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';

class BootScreen extends StatefulWidget {
  const BootScreen({super.key});

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.read(context).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final accuracy = controller.locationReady ? controller.accuracy : null;
    final checking = controller.initializing ||
        (!controller.locationReady && controller.locationError == null);

    final selfCheckStatus = controller.allReady
        ? '全部就绪'
        : checking
            ? '正在自检'
            : '部分未就绪';

    final messages = <String>[];
    if (controller.cameraError != null) {
      messages.add(controller.cameraError!);
    }
    if (controller.locationError != null) {
      messages.add(controller.locationError!);
    }
    if (controller.addressError != null &&
        !controller.addressReady &&
        !controller.addressLoading) {
      messages.add('详细地址：${controller.addressError!}');
    }

    final rows = <_CheckItem>[
      _CheckItem(
        icon: Icons.camera_alt_outlined,
        label: '相机模块',
        value: controller.cameraReady
            ? '已就绪'
            : controller.cameraError != null
                ? '未就绪'
                : '初始化中…',
        done: controller.cameraReady,
        loading: !controller.cameraReady && controller.cameraError == null,
      ),
      _CheckItem(
        icon: Icons.explore_outlined,
        label: controller.highAccuracy ? '高精度定位' : '快速定位',
        value: controller.locationReady
            ? '已锁定 · ${formatAccuracy(accuracy)}'
            : controller.locationError != null
                ? '未就绪'
                : '定位中…',
        done: controller.locationReady,
        loading: !controller.locationReady && controller.locationError == null,
      ),
      _CheckItem(
        icon: Icons.access_time,
        label: '时间校准',
        value: controller.locationReady
            ? '偏差 ${formatTimeOffset(controller.timeOffsetSeconds)}'
            : controller.locationError != null
                ? '未就绪'
                : '等待定位',
        done: controller.locationReady,
        loading: !controller.locationReady && controller.locationError == null,
      ),
      _CheckItem(
        icon: Icons.location_on_outlined,
        label: '详细地址',
        value: controller.addressLoading
            ? '解析中…'
            : controller.addressReady
                ? '解析完成'
                : controller.addressError != null
                    ? '解析失败'
                    : '待解析',
        done: controller.addressReady,
        loading: !controller.addressReady && controller.addressError == null,
      ),
    ];

    return AppScaffold(
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BrandMark(),
                      const Spacer(),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(color: AppColors.accentSoft, spreadRadius: 3),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '本地模式',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 24),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '零点\n相机',
                                style: TextStyle(
                                  fontSize: 52,
                                  height: 0.98,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -1.0,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                '真实时间，真实地点。\n按下快门，就不再变化。',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppColors.muted,
                                  height: 1.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _PrecisionDial(
                          accuracy: accuracy,
                          loading: !controller.locationReady &&
                              controller.locationError == null,
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const Text(
                        '启动自检',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const Spacer(),
                      if (controller.allReady) ...[
                        const Icon(Icons.check, size: 14, color: AppColors.accent),
                        const SizedBox(width: 4),
                        const Text(
                          '全部就绪',
                          style: TextStyle(fontSize: 12, color: AppColors.accent),
                        ),
                      ] else
                        Text(
                          selfCheckStatus,
                          style: const TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: Column(
                      children: [
                        for (final row in rows) _CheckRow(item: row),
                      ],
                    ),
                  ),
                  if (!controller.initializing &&
                      !controller.locationReady &&
                      controller.locationError == null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            controller.highAccuracy
                                ? '高精度搜星受室内和卫星信号影响，可先用快速定位。'
                                : '已切换快速定位，精度会降低，正在获取位置…',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                        if (controller.highAccuracy)
                          TextButton(
                            onPressed: () => controller.setHighAccuracy(false),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.accent,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              '快速定位',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    '禹州锝氘云科技·input制作·承诺永久免费',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                  if (messages.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _ErrorCard(
                      messages: messages,
                      controller: controller,
                    ),
                  ],
                  const Spacer(),
                  const SizedBox(height: 24),
                  AppButton(
                    label: controller.initializing ? '正在自检…' : '开始拍摄',
                    icon: Icons.arrow_forward,
                    iconAfter: true,
                    block: true,
                    loading: controller.initializing,
                    onPressed: () {
                      Navigator.of(context).pushReplacementNamed('/camera');
                    },
                  ),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      '不登录 · 无广告 · 模板全部免费',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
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

class _CheckItem {
  const _CheckItem({
    required this.icon,
    required this.label,
    required this.value,
    this.done = false,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool done;
  final bool loading;
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.item});

  final _CheckItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.line),
            ),
            child: item.loading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: AppColors.accent,
                    ),
                  )
                : Icon(item.icon, size: 15, color: AppColors.text),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item.label,
              style: const TextStyle(fontSize: 14, color: AppColors.text),
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: Text(
              item.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                color: item.done ? AppColors.success : AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.messages, required this.controller});

  final List<String> messages;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final needsSettings = messages.any(
      (message) => message.contains('权限') || message.contains('系统设置'),
    );
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '部分能力未就绪',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          for (final message in messages)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.muted,
                  height: 1.55,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: '重新检查',
                  icon: Icons.refresh,
                  ghost: true,
                  block: true,
                  onPressed: controller.recheckEnvironment,
                ),
              ),
              if (needsSettings) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    label: '系统设置',
                    icon: Icons.settings_outlined,
                    ghost: true,
                    block: true,
                    onPressed: controller.openSystemSettings,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PrecisionDial extends StatelessWidget {
  const _PrecisionDial({this.accuracy, this.loading = false});

  final double? accuracy;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final value = accuracy == null ? '--' : accuracy!.round().toString();
    return SizedBox(
      width: 136,
      height: 136,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _DialPainter(showProgress: !loading)),
          if (loading)
            const Center(
              child: SizedBox(
                width: 120,
                height: 120,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: AppColors.accent,
                ),
              ),
            ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '±',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: AppColors.accent,
                        ),
                      ),
                      TextSpan(
                        text: value,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent,
                          letterSpacing: -0.6,
                        ),
                      ),
                      TextSpan(
                        text: ' m',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '定位精度',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({this.showProgress = true});

  final bool showProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 140;
    canvas.save();
    canvas.scale(scale);
    const center = Offset(70, 70);

    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.line;
    canvas.drawCircle(center, 60, outer);

    final dotted = Paint()..color = AppColors.lineStrong;
    for (var index = 0; index < 72; index++) {
      final angle = index * 2 * math.pi / 72;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * 48;
      canvas.drawCircle(point, 0.7, dotted);
    }

    if (showProgress) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = AppColors.text;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 60),
        -math.pi / 2,
        math.pi / 3,
        false,
        arc,
      );

      final end =
          center + Offset(math.cos(-math.pi / 6), math.sin(-math.pi / 6)) * 60;
      canvas.drawCircle(end, 3, Paint()..color = AppColors.accent);
    }

    final tick = Paint()
      ..color = AppColors.text.withValues(alpha: 0.35)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(70, 2), const Offset(70, 8), tick);
    canvas.drawLine(const Offset(70, 132), const Offset(70, 138), tick);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _DialPainter &&
        oldDelegate.showProgress != showProgress;
  }
}
