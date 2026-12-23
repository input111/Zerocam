import 'dart:async';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/app_template.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_toast.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';

class MineScreen extends StatelessWidget {
  const MineScreen({super.key});

  Future<void> _openSponsorSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: const Color(0x7018181B),
      builder: (sheetContext) {
        final maxHeight = MediaQuery.of(sheetContext).size.height * 0.9;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: const _SponsorSheet(),
        );
      },
    );
  }

  void _openTemplates(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/templates', (route) => false);
  }

  void _openPrecision(BuildContext context) {
    Navigator.of(context).pushNamed('/precision');
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final accuracyText = controller.locationReady
        ? formatAccuracy(controller.accuracy)
        : '--';
    final locationValue = controller.locationReady
        ? '${formatAccuracy(controller.accuracy)} · 已比对'
        : '等待定位';

    return AppScaffold(
      child: Column(
        children: [
          const AppPageTitle(title: '我的', subtitle: '不用登录，也能完整使用。'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PromiseCard(
                    accuracyText: accuracyText,
                    templateCount: kTemplates.length,
                  ),
                  AppCard(
                    margin: const EdgeInsets.only(top: 12),
                    child: _NavRow(
                      icon: Icons.favorite_border,
                      accentIcon: true,
                      height: 44,
                      label: '赞助开发者',
                      value: '微信收款码',
                      onTap: () => _openSponsorSheet(context),
                    ),
                  ),
                  const _GroupLabel('拍摄'),
                  AppCard(
                    child: Column(
                      children: [
                        _NavRow(
                          icon: Icons.grid_view_outlined,
                          label: '默认水印模板',
                          value: controller.active.name,
                          onTap: () => _openTemplates(context),
                        ),
                        const AppDivider(),
                        _NavRow(
                          icon: Icons.location_on_outlined,
                          label: '定位与时间',
                          value: locationValue,
                          onTap: () => _openPrecision(context),
                        ),
                        const AppDivider(),
                        _NavRow(
                          icon: Icons.lock_outline,
                          label: '拍照后锁定定位',
                          value: '已开启',
                          onTap: () => _openPrecision(context),
                        ),
                        const AppDivider(),
                        _NavRow(
                          icon: Icons.tune,
                          label: '高级功能',
                          onTap: () =>
                              Navigator.of(context).pushNamed('/advanced'),
                        ),
                      ],
                    ),
                  ),
                  const _GroupLabel('数据'),
                  AppCard(
                    child: Column(
                      children: [
                        _NavRow(
                          icon: Icons.location_searching_outlined,
                          label: '地址解析',
                          value: '系统 + OSM 备用',
                          onTap: () => _openPrecision(context),
                        ),
                        const AppDivider(),
                        _NavRow(
                          icon: Icons.wifi_outlined,
                          label: '网络权限',
                          value: '地址备用 / NTP 对时',
                          showChevron: false,
                          onTap: () => showAppToast(
                            '网络仅用于：1) 系统地址解析失败时的免费 OSM Photon 备用解析；2) 免费公共 NTP 对时。定位本身不依赖网络，不接入商业地图 API。',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const _GroupLabel('体验'),
                  AppCard(
                    child: _SwitchRow(
                      icon: Icons.vibration,
                      label: '触感震动',
                      subtitle: '按钮点击时触发线性马达反馈',
                      value: controller.hapticEnabled,
                      onChanged: (value) {
                        unawaited(controller.setHapticEnabled(value));
                        showAppToast(value ? '触感震动已开启' : '触感震动已关闭');
                      },
                    ),
                  ),
                  const _GroupLabel('关于'),
                  AppCard(
                    child: Column(
                      children: [
                        _NavRow(
                          icon: Icons.verified_user_outlined,
                          label: '免费承诺',
                          value: '永久免费',
                          showChevron: false,
                          onTap: () => showAppToast('没有订阅、内购和广告，模板全部免费。'),
                        ),
                        const AppDivider(),
                        _NavRow(
                          icon: Icons.settings_outlined,
                          label: '版本',
                          value: '1.3.1',
                          showChevron: false,
                          onTap: () =>
                              showAppToast('零点相机 1.3.1 · Android / iOS'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const _AppFoot(),
                ],
              ),
            ),
          ),
          const AppTabBar(activeIndex: 2),
        ],
      ),
    );
  }
}

class _PromiseCard extends StatelessWidget {
  const _PromiseCard({required this.accuracyText, required this.templateCount});

  final String accuracyText;
  final int templateCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrandMark(size: 22),
              const SizedBox(width: 8),
              const Text(
                '零点相机',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.14,
                ),
              ),
              const Spacer(),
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
              const Text(
                '免费模式',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '所有模板免费，\n照片只留在这台手机。',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: -0.48,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '不登录、不订阅，照片只保存在本机。',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.muted,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _PromiseStat(
                    value: '$templateCount',
                    unit: '套',
                    label: '水印模板',
                  ),
                ),
                Container(width: 1, height: 40, color: AppColors.line),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: const _PromiseStat(
                      value: '0',
                      unit: '元',
                      label: '付费项目',
                    ),
                  ),
                ),
                Container(width: 1, height: 40, color: AppColors.line),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: _PromiseStat(
                      value: accuracyText,
                      unit: '',
                      label: '定位精度',
                    ),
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

class _PromiseStat extends StatelessWidget {
  const _PromiseStat({
    required this.value,
    required this.unit,
    required this.label,
  });

  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  letterSpacing: -0.44,
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 2),
              Text(
                unit,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted,
                  height: 1.2,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.muted,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.muted,
          letterSpacing: 0.24,
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.accentIcon = false,
    this.showChevron = true,
    this.height = 56,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool accentIcon;
  final bool showChevron;
  final double height;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return Semantics(
      button: true,
      label: hasValue ? '$label，$value' : label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: HapticService.wrap(onTap),
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: accentIcon ? AppColors.accent : AppColors.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: AppColors.text),
                  ),
                ),
                if (hasValue) ...[
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      value!,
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
                if (showChevron) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: AppColors.faint,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 14, color: AppColors.text),
                  ),
                  const SizedBox(height: 2),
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
            AppSwitch(value: value, semanticLabel: label, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _AppFoot extends StatelessWidget {
  const _AppFoot();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        BrandMark(size: 22),
        SizedBox(height: 7),
        Text(
          '时间与地点，拍下即锁定。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
        ),
      ],
    );
  }
}

class _SponsorSheet extends StatelessWidget {
  const _SponsorSheet();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      namesRoute: true,
      label: '赞助开发者',
      child: Container(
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '赞助开发者',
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
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '如果零点相机对你有用，欢迎请我喝杯咖啡。所有功能仍然免费，赞助不会解锁额外功能。',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    height: 1.65,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      boxShadow: AppShadows.photo,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 258),
                        child: AspectRatio(
                          aspectRatio: 1118 / 1524,
                          child: Semantics(
                            image: true,
                            label: '开发者微信收款码，昵称 input(*博)',
                            child: Image.asset(
                              'assets/images/sponsor-wechat.jpg',
                              fit: BoxFit.cover,
                              cacheWidth: 800,
                              errorBuilder: (_, _, _) => const ColoredBox(
                                color: AppColors.surface2,
                                child: Center(
                                  child: Text(
                                    '收款码加载失败',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '微信扫码 · input(*博)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
