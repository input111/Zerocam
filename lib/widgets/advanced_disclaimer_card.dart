import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common.dart';

const String kAdvancedDisclaimerText =
    '高级功能允许在本次拍摄中手动修改水印里的时间、经纬度、地址、海拔、定位精度、项目、天气和备注。'
    '仅用于获得授权的现场记录、测试或演示，不代表真实拍摄信息；请勿用于伪造证据、考勤打卡、'
    '保险理赔或其他可能误导他人的用途。修改仅在本次拍摄生效，不会写入模板；'
    '生成的照片和视频不会额外标注“已编辑”，请自行承担使用责任。';

/// 高级功能免责声明。只出现在应用界面里，不会写进生成的照片或视频。
class AdvancedDisclaimerCard extends StatelessWidget {
  const AdvancedDisclaimerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.info_outline,
              size: 18,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              kAdvancedDisclaimerText,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                height: 1.65,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
