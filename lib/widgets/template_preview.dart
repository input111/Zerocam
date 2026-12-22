import 'package:flutter/material.dart';

const List<Shadow> _previewShadows = [
  Shadow(color: Color(0xD9000000), blurRadius: 4, offset: Offset(0, 1)),
];

class _PreviewSpec {
  const _PreviewSpec({
    this.title,
    this.big,
    this.accent = false,
    this.rows = const [],
    this.right = false,
    this.scene,
    this.ydRows = const [],
  });

  final String? title;
  final String? big;
  final bool accent;
  final List<String> rows;
  final bool right;
  final String? scene;
  final List<String> ydRows;
}

const Map<String, _PreviewSpec> _specs = {
  'yuandao': _PreviewSpec(
    scene: '现场拍照',
    ydRows: [
      '经度：120.128331',
      '纬度：30.276142',
      '地址：文三路 478 号',
      '时间：2026-12-22 09:41:07',
    ],
  ),
  'engineering': _PreviewSpec(
    title: '工程巡检',
    big: '09:41',
    rows: ['12.22 周二 · 文三路 478 号', 'N 30.2761° E 120.1283°'],
  ),
  'attendance': _PreviewSpec(
    title: '到岗打卡',
    big: '09:41',
    rows: ['2026.12.22 周二', '文三路 478 号'],
  ),
  'evidence': _PreviewSpec(
    title: '现场取证',
    big: '09:41:07',
    rows: ['2026.12.22 周二', 'N 30.2761° E 120.1283°'],
  ),
  'patrol': _PreviewSpec(
    title: '安全巡查',
    big: '正常',
    accent: true,
    rows: ['09:41 · 城西仓储中心', '消防通道正常'],
  ),
  'visit': _PreviewSpec(
    title: '外勤拜访',
    big: '09:41',
    rows: ['客户 云栖科技', '文三路 478 号'],
  ),
  'store': _PreviewSpec(
    title: '门店陈列',
    big: '已完成',
    accent: true,
    rows: ['湖滨店 · 秋季陈列', '2026.12.22 09:41'],
    right: true,
  ),
  'acceptance': _PreviewSpec(
    title: '交付验收',
    big: '通过',
    accent: true,
    rows: ['云栖公寓 2 单元 602', '2026.12.22 09:41'],
  ),
  'daily': _PreviewSpec(
    big: '12.22',
    rows: ['周二 · 多云 9°C', '杭州 · 文三路'],
  ),
};

/// 模板库卡片里的纯文字水印预览。
class TemplatePreview extends StatelessWidget {
  const TemplatePreview({super.key, required this.templateId});

  final String templateId;

  @override
  Widget build(BuildContext context) {
    final spec = _specs[templateId] ?? _specs['engineering']!;
    final isYuanDao = spec.ydRows.isNotEmpty;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (spec.scene != null)
            Align(
              alignment: const Alignment(0, -0.14),
              child: Text(
                spec.scene!,
                style: const TextStyle(
                  color: Color(0x6BFFFFFF),
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  height: 1,
                  shadows: [
                    Shadow(color: Color(0x33000000), blurRadius: 2),
                  ],
                ),
              ),
            ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: isYuanDao
                ? _buildYuanDao(spec)
                : _buildGeneric(spec),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneric(_PreviewSpec spec) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          spec.right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          '零点相机',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xC7FFFFFF),
            fontSize: 10,
            fontWeight: FontWeight.w500,
            height: 1.25,
            letterSpacing: 0.4,
            shadows: _previewShadows,
          ),
        ),
        if (spec.title != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              spec.title!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.25,
                shadows: _previewShadows,
              ),
            ),
          ),
        if (spec.big != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              spec.big!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: spec.accent ? const Color(0xFFBFDBFE) : Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w600,
                height: 1.05,
                letterSpacing: -0.5,
                shadows: _previewShadows,
              ),
            ),
          ),
        for (final row in spec.rows)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              row,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: spec.right ? TextAlign.right : TextAlign.left,
              style: const TextStyle(
                color: Color(0xF0FFFFFF),
                fontSize: 10,
                height: 1.45,
                shadows: _previewShadows,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildYuanDao(_PreviewSpec spec) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final row in spec.ydRows)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              row,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xF0FFFFFF),
                fontSize: 10,
                height: 1.45,
                shadows: _previewShadows,
              ),
            ),
          ),
      ],
    );
  }
}
