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
  'official': _PreviewSpec(big: '时间', rows: ['项目 · 现场', '地址 · 经纬度', '精度 · 备注']),
  'yuandao': _PreviewSpec(
    scene: '现场拍照',
    ydRows: ['经度：—', '纬度：—', '地址：—', '时间：—'],
  ),
  'engineering': _PreviewSpec(
    title: '工程巡检',
    big: '时间',
    rows: ['项目 · 现场', '经纬度信息'],
  ),
  'attendance': _PreviewSpec(
    title: '到岗打卡',
    big: '时间',
    rows: ['日期 · 时间', '地址信息'],
  ),
  'evidence': _PreviewSpec(
    title: '现场取证',
    big: '时间',
    rows: ['日期 · 时间', '经纬度信息'],
  ),
  'patrol': _PreviewSpec(
    title: '安全巡查',
    big: '记录',
    accent: true,
    rows: ['项目 · 时间', '备注信息'],
  ),
  'visit': _PreviewSpec(title: '外勤拜访', big: '时间', rows: ['客户 · 项目', '地址信息']),
  'store': _PreviewSpec(
    title: '门店陈列',
    big: '记录',
    accent: true,
    rows: ['项目 · 时间', '备注信息'],
    right: true,
  ),
  'acceptance': _PreviewSpec(
    title: '交付验收',
    big: '记录',
    accent: true,
    rows: ['项目 · 现场', '时间信息'],
  ),
  'daily': _PreviewSpec(big: '日期', rows: ['时间 · 天气', '地址信息']),
  'construction': _PreviewSpec(
    title: '施工记录',
    big: '时间',
    rows: ['项目 · 现场', '经纬度信息'],
  ),
  'warehouse': _PreviewSpec(
    title: '仓储盘点',
    big: '记录',
    rows: ['项目 · 时间', '备注信息'],
  ),
  'meeting': _PreviewSpec(title: '会议记录', big: '时间', rows: ['项目 · 时间', '备注信息']),
  'location': _PreviewSpec(
    title: '位置打卡',
    big: '时间',
    rows: ['日期 · 时间', '经纬度信息'],
  ),
  'quality': _PreviewSpec(
    title: '质量巡检',
    big: '记录',
    accent: true,
    rows: ['项目 · 时间', '经纬度信息'],
  ),
  'lifestyle': _PreviewSpec(
    title: '生活随拍',
    big: '日期',
    rows: ['时间 · 天气', '地址信息'],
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
                  shadows: [Shadow(color: Color(0x33000000), blurRadius: 2)],
                ),
              ),
            ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: isYuanDao ? _buildYuanDao(spec) : _buildGeneric(spec),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneric(_PreviewSpec spec) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: spec.right
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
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
