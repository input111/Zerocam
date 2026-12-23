import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_toast.dart';
import '../widgets/common.dart';

class PrecisionScreen extends StatefulWidget {
  const PrecisionScreen({super.key});

  @override
  State<PrecisionScreen> createState() => _PrecisionScreenState();
}

class _PrecisionScreenState extends State<PrecisionScreen> {
  late final TextEditingController _addressController;
  bool _recalibrating = false;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(
      text: AppScope.read(context).addressExtra,
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _saveAddress() async {
    final controller = AppScope.read(context);
    final value = _addressController.text.trim().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    await controller.setAddressExtra(value);
    if (!mounted) return;
    _addressController.text = value;
    _addressController.selection = TextSelection.collapsed(
      offset: _addressController.text.length,
    );
    showAppToast(value.isEmpty ? '已清除补充门牌' : '门牌已保存 · 拍照时一并锁定');
  }

  Future<void> _recalibrate() async {
    if (_recalibrating) return;
    setState(() => _recalibrating = true);
    final controller = AppScope.read(context);
    try {
      await controller.recalibrateTime();
      if (mounted) {
        showAppToast(
          '校准完成 · 时间偏差 ${formatTimeOffset(controller.timeOffsetSeconds)}',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppToast(
          controller.locationUsingCache
              ? '实时定位尚未到达，请稍候再校准'
              : controller.timeCalibrationInvalid
              ? '定位时间戳不可靠，无法校准时间'
              : '定位暂不可用，请检查定位权限',
        );
      }
    } finally {
      if (mounted) setState(() => _recalibrating = false);
    }
  }

  Future<void> _copyDiagnostics() async {
    final controller = AppScope.read(context);
    await Clipboard.setData(
      ClipboardData(text: controller.locationDiagnosticsText),
    );
    if (mounted) showAppToast('定位诊断已复制');
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final accuracy = controller.locationReady ? controller.accuracy : null;
    final currentAddress = controller.displayAddress.isNotEmpty
        ? controller.displayAddress
        : controller.addressLoading
        ? '正在解析…'
        : '暂未解析';
    final updateText = controller.realtime && controller.updateHz != null
        ? '${controller.updateHz!.toStringAsFixed(1)} Hz'
        : '--';
    final firstLiveMs = controller.firstLiveFixLatencyMs;
    final firstUsableMs = controller.firstUsableLatencyMs;
    final firstFixText = firstLiveMs != null
        ? '$firstLiveMs ms'
        : firstUsableMs != null
        ? '缓存 $firstUsableMs ms'
        : '—';
    final addressElapsed = controller.addressElapsedMs;
    final addressElapsedText = addressElapsed == null
        ? '—'
        : '$addressElapsed ms';
    final badge = controller.locationReady
        ? controller.locationUsingCache
              ? '缓存定位 · 实时优化'
              : controller.realtime
              ? '多源 · 实时更新'
              : '已暂停更新'
        : '正在定位';

    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: '定位与时间',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '当前定位精度',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: _MetricValue(accuracy: accuracy),
                        ),
                      ),
                      _MetricBadge(label: badge),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'GPS + 网络 + 系统融合 · ${controller.locationReady ? (controller.locationUsingCache ? '缓存可用，实时定位继续中' : '已获取初步位置，持续优化') : '等待定位'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _AccuracyScale(accuracy: accuracy),
                  const SizedBox(height: 20),
                  Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppColors.line),
                        bottom: BorderSide(color: AppColors.line),
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _FactCell(
                              value: formatTimeOffset(
                                controller.timeOffsetSeconds,
                              ),
                              label: '时间偏差',
                              leftPadding: 0,
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: AppColors.line,
                          ),
                          Expanded(
                            child: _FactCell(
                              value: formatAltitude(controller.altitude),
                              label: '海拔',
                              leftPadding: 10,
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: AppColors.line,
                          ),
                          Expanded(
                            child: _FactCell(
                              value: updateText,
                              label: '更新频率',
                              leftPadding: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const _SectionHeading(
                    title: '定位与地址',
                    trailing: '系统 + OSM 备用',
                  ),
                  AppCard(
                    child: Column(
                      children: [
                        const _ValueSettingRow(
                          title: '定位模式',
                          subtitle: 'GPS/北斗、网络和系统融合并行；快速定位默认开启',
                          value: '自动',
                          ok: true,
                        ),
                        const AppDivider(),
                        _ToggleSettingRow(
                          title: '实时更新',
                          subtitle: '持续订阅位置；进入后台自动释放',
                          value: controller.realtime,
                          semanticLabel: '实时更新定位',
                          onChanged: (value) {
                            unawaited(controller.setRealtime(value));
                            showAppToast(value ? '实时更新已开启' : '已暂停实时更新');
                          },
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '地址解析',
                          subtitle: '系统 Geocoder 优先，超时/失败用 OSM 备用；异步解析',
                          value: controller.addressStatusText,
                          ok: controller.addressReady,
                        ),
                      ],
                    ),
                  ),
                  const _SectionHeading(title: '时间', trailing: 'NTP / 定位时间戳'),
                  AppCard(
                    child: Column(
                      children: [
                        _ValueSettingRow(
                          title: '时间来源',
                          value: controller.timeSourceLabel,
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '系统时间偏差',
                          value: formatTimeOffset(controller.timeOffsetSeconds),
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '校准状态',
                          subtitle: '缓存只先显示坐标，不参与对时',
                          value: controller.timeCalibrationStatus,
                          ok: controller.timeCalibrated,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LockNote(),
                  const _SectionHeading(title: '补充门牌', trailing: '仅保存在本机'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Semantics(
                          label: '补充门牌',
                          child: TextField(
                            controller: _addressController,
                            maxLength: 24,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _saveAddress(),
                            decoration: const InputDecoration(
                              hintText: '补充楼栋、单元或门牌（选填）',
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        height: 48,
                        child: OutlinedButton(
                          onPressed: HapticService.wrap(_saveAddress),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: AppColors.text,
                            backgroundColor: AppColors.surface,
                            side: const BorderSide(color: AppColors.line),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          child: const Text('保存'),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 2),
                    child: Text(
                      '当前地址：$currentAddress',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.65,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4, left: 2, right: 2),
                    child: Text(
                      '系统 Geocoder 解析到道路与地标；超时或失败时用免费 OSM 备用。门牌、楼栋可在这里手动补全，拍照时一并锁定。',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.65,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    label: _recalibrating ? '正在校准…' : '重新校准时间',
                    icon: Icons.refresh,
                    ghost: true,
                    block: true,
                    loading: _recalibrating,
                    onPressed: _recalibrate,
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Center(
                      child: Text(
                        '地址解析：系统 Geocoder 优先；备用 © OpenStreetMap contributors（Photon）\n对时：免费公共 NTP；地址仅在系统解析失败或只返回非中文地址时联网',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                          height: 1.65,
                        ),
                      ),
                    ),
                  ),
                  const _SectionHeading(title: '定位诊断', trailing: '仅本机'),
                  AppCard(
                    child: Column(
                      children: [
                        _ValueSettingRow(
                          title: 'Provider',
                          subtitle: controller.providerStatusSummary,
                          value:
                              '${controller.currentLocationProvider}'
                              '${controller.locationUsingCache
                                  ? '（缓存）'
                                  : controller.locationReady
                                  ? '（实时）'
                                  : ''}',
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '首次定位',
                          subtitle: '从开始搜索到首个实时点',
                          value: firstFixText,
                          ok: firstLiveMs != null,
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '卫星数量',
                          subtitle: 'GPS/北斗等 GNSS 在视/参与定位',
                          value: controller.satelliteCount == null
                              ? '不可用'
                              : '${controller.satelliteCount} 颗 · 在用 ${controller.satellitesUsed ?? '—'}',
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '权限',
                          subtitle:
                              '相机 ${controller.cameraPermissionStatus} · '
                              '麦克风 ${controller.microphonePermissionStatus}',
                          value: '定位 ${controller.locationPermissionStatus}',
                          ok: controller.locationPermissionStatus == '已授权',
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '缓存时效',
                          subtitle: controller.cacheDecision,
                          value: controller.cacheAgeSeconds == null
                              ? '无有效缓存'
                              : '启动时 ${controller.cacheAgeSeconds} 秒前',
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '地址解析',
                          subtitle: controller.addressSource == null
                              ? (controller.addressLoading ? '解析中…' : '尚未解析')
                              : controller.addressSource!,
                          value: addressElapsedText,
                          ok: controller.addressReady,
                        ),
                        const AppDivider(),
                        _ValueSettingRow(
                          title: '时间校准',
                          subtitle: controller.timeSourceLabel,
                          value: controller.timeCalibrationStatus,
                          ok: controller.timeCalibrated,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    label: '复制定位诊断',
                    icon: Icons.copy,
                    ghost: true,
                    block: true,
                    onPressed: _copyDiagnostics,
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

class _MetricValue extends StatelessWidget {
  const _MetricValue({this.accuracy});

  final double? accuracy;

  @override
  Widget build(BuildContext context) {
    final rounded = accuracy?.round();
    final value = rounded == null
        ? '--'
        : rounded < 1
        ? '1'
        : rounded.toString();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '±',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              color: AppColors.accent,
              height: 1,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 82,
            fontWeight: FontWeight.w600,
            height: 0.9,
            letterSpacing: -2.4,
            color: AppColors.accent,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 6, top: 52),
          child: Text(
            'm',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              color: AppColors.accent,
              height: 1,
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: AppColors.accentSoft, spreadRadius: 3),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11, height: 1.2)),
        ],
      ),
    );
  }
}

class _AccuracyScale extends StatelessWidget {
  const _AccuracyScale({this.accuracy});

  final double? accuracy;

  // 不同精度量级使用不同刻度，避免 200 m 时仍然把刻度画到 20 m。
  List<double> _ticksFor(double? value) {
    if (value == null || value <= 20) return const [1, 3, 5, 10, 20];
    if (value <= 50) return const [3, 5, 10, 20, 50];
    if (value <= 100) return const [5, 10, 20, 50, 100];
    if (value <= 200) return const [10, 20, 50, 100, 200];
    if (value <= 500) return const [20, 50, 100, 200, 500];
    if (value <= 1000) return const [50, 100, 200, 500, 1000];
    if (value <= 2000) return const [100, 200, 500, 1000, 2000];
    return const [200, 500, 1000, 2000, 5000];
  }

  double _fraction(double? value, List<double> ticks) {
    if (value == null) return 0;
    final clamped = value.clamp(ticks.first, ticks.last).toDouble();
    for (var index = 0; index < ticks.length - 1; index++) {
      if (clamped <= ticks[index + 1]) {
        final segment =
            (clamped - ticks[index]) / (ticks[index + 1] - ticks[index]);
        return (index + segment) / (ticks.length - 1);
      }
    }
    return 1;
  }

  int _closestTick(double? value, List<double> ticks) {
    if (value == null) return 1;
    var closest = 0;
    var distance = double.infinity;
    for (var index = 0; index < ticks.length; index++) {
      final current = (value - ticks[index]).abs();
      if (current < distance) {
        distance = current;
        closest = index;
      }
    }
    return closest;
  }

  @override
  Widget build(BuildContext context) {
    final ticks = _ticksFor(accuracy);
    final fraction = _fraction(accuracy, ticks);
    final closest = _closestTick(accuracy, ticks);
    return Column(
      children: [
        SizedBox(
          height: 14,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth - 12;
              final markerLeft = 6 + width * fraction - 5.5;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 6,
                    right: 6,
                    top: 6,
                    height: 1,
                    child: const ColoredBox(color: AppColors.line),
                  ),
                  Positioned(
                    left: 6,
                    top: 6,
                    width: width * fraction,
                    height: 1,
                    child: const ColoredBox(color: AppColors.text),
                  ),
                  if (accuracy != null)
                    Positioned(
                      left: markerLeft,
                      top: 0,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.bg, width: 3),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var index = 0; index < ticks.length; index++)
              Expanded(
                child: Align(
                  alignment: index == 0
                      ? Alignment.centerLeft
                      : index == ticks.length - 1
                      ? Alignment.centerRight
                      : Alignment.center,
                  child: Text(
                    '${ticks[index].round()} m',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: index == closest
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: index == closest
                          ? AppColors.text
                          : AppColors.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FactCell extends StatelessWidget {
  const _FactCell({
    required this.value,
    required this.label,
    required this.leftPadding,
  });

  final String value;
  final String label;
  final double leftPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(leftPadding, 13, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.35,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 24, 2, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class _ToggleSettingRow extends StatelessWidget {
  const _ToggleSettingRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.semanticLabel,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final String semanticLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AppSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: semanticLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class _ValueSettingRow extends StatelessWidget {
  const _ValueSettingRow({
    required this.title,
    this.subtitle,
    required this.value,
    this.ok = false,
  });

  final String title;
  final String? subtitle;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ok) ...[
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: AppColors.accentSoft, spreadRadius: 3),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LockNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.lock_outline, size: 18, color: AppColors.text),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '按下快门，数据随即锁定',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '时间、坐标、精度与地址作为同一份快照写入照片，之后的定位刷新和地址补全都不会改动成片。',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    height: 1.65,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
