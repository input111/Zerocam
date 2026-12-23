import 'package:flutter/material.dart';

import '../models/app_template.dart';
import '../models/watermark_data.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

const List<Shadow> _wmShadows = [
  Shadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 1)),
];

const List<Shadow> _wmSoftShadows = [
  Shadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 1)),
];

/// 相机、编辑页和结果页共用的实时水印层。需要放进一个 Stack，外层用 Positioned.fill。
class WatermarkOverlay extends StatelessWidget {
  const WatermarkOverlay({super.key, required this.data, this.onTap});

  final WatermarkData data;

  /// 相机页传入后，水印信息区（含经纬度、地址、时间）可点击进入水印设置。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: onTap == null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 300;
          if (data.isYuanDao) {
            return _buildYuanDao(narrow);
          }
          return _buildGeneric(narrow);
        },
      ),
    );
  }

  Widget _buildGeneric(bool narrow) {
    final fields = data.fields;
    final timeSize = narrow ? 28.0 : 34.0;
    final dateSize = narrow ? 10.0 : 12.0;
    final metaSize = narrow ? 9.0 : 10.0;

    final metaChildren = <Widget>[];
    if (fields[FieldKey.coords] == true) {
      metaChildren.add(
        Text(
          formatCoordinatesInline(data.latitude, data.longitude),
          style: _metaStyle(metaSize),
        ),
      );
    }
    if (fields[FieldKey.altitude] == true) {
      metaChildren.add(
        Text(
          '海拔 ${formatAltitude(data.altitude)}',
          style: _metaStyle(metaSize),
        ),
      );
    }
    if (fields[FieldKey.accuracy] == true) {
      metaChildren.add(
        Text(formatAccuracy(data.accuracy), style: _metaStyle(metaSize)),
      );
    }

    final footChildren = <Widget>[];
    if (fields[FieldKey.weather] == true && data.weather.isNotEmpty) {
      footChildren.add(Text(data.weather, style: _metaStyle(metaSize)));
    }
    if (fields[FieldKey.remark] == true && data.remark.isNotEmpty) {
      footChildren.add(Text(data.remark, style: _metaStyle(metaSize)));
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: HapticService.wrap(onTap),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.showTitle)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 2,
                        height: 13,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              // “零点相机”这类模板名已经带品牌，不再重复显示
                              // “零点相机 / 零点相机”。
                              if (!data.templateName.startsWith('零点相机')) ...[
                                TextSpan(
                                  text: '零点相机',
                                  style: _kickerStyle(narrow),
                                ),
                                TextSpan(
                                  text: ' / ',
                                  style: _kickerStyle(narrow, opacity: 0.45),
                                ),
                              ],
                              TextSpan(
                                text: data.templateName,
                                style: _kickerStyle(narrow),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                if (fields[FieldKey.time] == true) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatClock(data.time),
                        style: TextStyle(
                          fontSize: timeSize,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.6,
                          color: Colors.white,
                          shadows: _wmShadows,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${formatDateDots(data.time)} ${weekdayZh(data.time)}',
                        style: TextStyle(
                          fontSize: dateSize,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                          shadows: _wmSoftShadows,
                        ),
                      ),
                    ],
                  ),
                ],
                if (fields[FieldKey.project] == true &&
                    data.project.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    data.project,
                    style: TextStyle(
                      fontSize: narrow ? 12 : 13,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      color: Colors.white,
                      shadows: _wmShadows,
                    ),
                  ),
                ],
                if (fields[FieldKey.address] == true &&
                    data.address.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    data.address,
                    style: TextStyle(
                      fontSize: narrow ? 11 : 12,
                      height: 1.45,
                      color: Colors.white.withValues(alpha: 0.92),
                      shadows: _wmSoftShadows,
                    ),
                  ),
                ],
                if (metaChildren.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(spacing: 12, runSpacing: 3, children: metaChildren),
                ],
                if (footChildren.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Wrap(spacing: 12, runSpacing: 3, children: footChildren),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildYuanDao(bool narrow) {
    final fields = data.fields;
    final sceneSize = narrow ? 42.0 : 58.0;
    final lineSize = narrow ? 12.0 : 13.0;

    final lines = <Widget>[];
    void addLine(String label, String value) {
      lines.add(
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: label, style: _ydLineStyle(lineSize)),
              TextSpan(
                text: value,
                style: _ydLineStyle(lineSize, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      );
    }

    if (fields[FieldKey.coords] == true) {
      addLine('经度：', formatLongitudeValue(data.longitude));
      addLine('纬度：', formatLatitudeValue(data.latitude));
    }
    if (fields[FieldKey.address] == true && data.address.isNotEmpty) {
      addLine('地址：', data.address);
    }
    if (fields[FieldKey.time] == true) {
      addLine('时间：', formatDateTimeDashes(data.time));
    }
    if (fields[FieldKey.altitude] == true) {
      addLine('海拔：', formatAltitude(data.altitude));
    }
    if (fields[FieldKey.accuracy] == true) {
      addLine('定位精度：', formatAccuracy(data.accuracy));
    }
    if (fields[FieldKey.weather] == true && data.weather.isNotEmpty) {
      addLine('天气：', data.weather);
    }
    if (fields[FieldKey.remark] == true && data.remark.isNotEmpty) {
      addLine('备注：', data.remark);
    }

    final showScene =
        fields[FieldKey.project] == true && data.project.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (showScene)
          Align(
            alignment: const Alignment(0, -0.06),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: HapticService.wrap(onTap),
              child: Text(
                data.project,
                style: TextStyle(
                  fontSize: sceneSize,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: sceneSize * 0.04,
                  color: Colors.white.withValues(alpha: 0.42),
                  shadows: const [
                    Shadow(
                      color: Color(0x33000000),
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (lines.isNotEmpty)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: HapticService.wrap(onTap),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: lines,
              ),
            ),
          ),
      ],
    );
  }

  TextStyle _kickerStyle(bool narrow, {double opacity = 1}) {
    return TextStyle(
      fontSize: narrow ? 11 : 12,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: Colors.white.withValues(alpha: opacity),
      shadows: _wmSoftShadows,
    );
  }

  TextStyle _metaStyle(double size) {
    return TextStyle(
      fontSize: size,
      height: 1.4,
      color: Colors.white.withValues(alpha: 0.82),
      shadows: _wmSoftShadows,
    );
  }

  TextStyle _ydLineStyle(double size, {FontWeight weight = FontWeight.w400}) {
    return TextStyle(
      fontSize: size,
      height: 1.62,
      fontWeight: weight,
      color: Colors.white,
      shadows: _wmShadows,
    );
  }
}

/// 统一的照片底部压暗层。放进照片 Stack 的底层，让白色水印在亮背景上也能读清。
class PhotoScrim extends StatelessWidget {
  const PhotoScrim({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x1A09090B),
              Color(0x0009090B),
              Color(0x0009090B),
              Color(0xB809090B),
            ],
            stops: [0, 0.24, 0.42, 1],
          ),
        ),
      ),
    );
  }
}
