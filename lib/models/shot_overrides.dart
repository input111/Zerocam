/// 高级水印编辑的单次拍摄覆盖值。
///
/// 所有字段都是可选的：null 表示使用真实定位 / 当前模板内容。
/// 该对象只存在内存中，数据不会写回模板；成功拍摄一张照片或一段视频后清空。
class ShotOverrides {
  String? templateName;
  DateTime? time;
  String? project;
  String? address;
  double? latitude;
  double? longitude;
  double? altitude;
  double? accuracy;
  String? weather;
  String? remark;

  bool get isEmpty =>
      templateName == null &&
      time == null &&
      project == null &&
      address == null &&
      latitude == null &&
      longitude == null &&
      altitude == null &&
      accuracy == null &&
      weather == null &&
      remark == null;

  bool get isNotEmpty => !isEmpty;

  void clear() {
    templateName = null;
    time = null;
    project = null;
    address = null;
    latitude = null;
    longitude = null;
    altitude = null;
    accuracy = null;
    weather = null;
    remark = null;
  }
}
