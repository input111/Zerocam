import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_template.dart';
import '../models/watermark_data.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';

/// 高级功能里的水印内容编辑表单。
///
/// 表单里的修改会实时写入 [AppController.shotOverrides]，不写入模板；
/// 拍摄一次后由拍摄页清空。
class WatermarkOverridesForm extends StatefulWidget {
  const WatermarkOverridesForm({
    super.key,
    required this.controller,
    this.enabled = true,
  });

  final AppController controller;
  final bool enabled;

  @override
  State<WatermarkOverridesForm> createState() => WatermarkOverridesFormState();
}

class WatermarkOverridesFormState extends State<WatermarkOverridesForm> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _project = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _latitude = TextEditingController();
  final TextEditingController _longitude = TextEditingController();
  final TextEditingController _latitudeOffset = TextEditingController();
  final TextEditingController _longitudeOffset = TextEditingController();
  final TextEditingController _altitude = TextEditingController();
  final TextEditingController _accuracy = TextEditingController();
  final TextEditingController _weather = TextEditingController();
  final TextEditingController _remark = TextEditingController();

  final Map<String, String?> _errors = {};
  late WatermarkData _base;
  bool _syncing = false;

  AppController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _base = _controller.buildWatermarkData(
      time: DateTime.now(),
      applyOverrides: false,
    );
    _fillFromCurrent();
    _attachListeners();
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _time,
      _project,
      _address,
      _latitude,
      _longitude,
      _latitudeOffset,
      _longitudeOffset,
      _altitude,
      _accuracy,
      _weather,
      _remark,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _attachListeners() {
    _title.addListener(
      () => _onString(_title.text, (o) => o.templateName = _title.text),
    );
    _project.addListener(
      () => _onString(_project.text, (o) => o.project = _project.text),
    );
    _address.addListener(
      () => _onString(_address.text, (o) => o.address = _address.text),
    );
    _weather.addListener(
      () => _onString(_weather.text, (o) => o.weather = _weather.text),
    );
    _remark.addListener(
      () => _onString(_remark.text, (o) => o.remark = _remark.text),
    );
    _time.addListener(_onTime);
    _latitude.addListener(_onLatitude);
    _longitude.addListener(_onLongitude);
    _latitudeOffset.addListener(_onLatitudeOffset);
    _longitudeOffset.addListener(_onLongitudeOffset);
    _altitude.addListener(_onAltitude);
    _accuracy.addListener(_onAccuracy);
  }

  void _onString(String value, void Function(dynamic o) assign) {
    if (_syncing || !widget.enabled) return;
    _controller.updateShotOverrides((o) => assign(o));
  }

  void _onTime() {
    if (_syncing || !widget.enabled) return;
    final text = _time.text.trim();
    final pattern = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}(:\d{2})?$');
    final parsed = pattern.hasMatch(text) ? DateTime.tryParse(text) : null;
    if (parsed == null) {
      _setError('time', '时间格式应为 YYYY-MM-DD HH:mm:ss');
      return;
    }
    _controller.updateShotOverrides((o) => o.time = parsed);
    _setError('time', null);
  }

  void _onLatitude() {
    if (_syncing || !widget.enabled) return;
    final value = double.tryParse(_latitude.text.trim());
    if (value == null || value < -90 || value > 90) {
      _setError('lat', '请输入 -90 到 90 之间的纬度');
      return;
    }
    _controller.updateShotOverrides((o) => o.latitude = value);
    _syncOffset(_latitudeOffset, value, _base.latitude);
    _setError('lat', null);
  }

  void _onLongitude() {
    if (_syncing || !widget.enabled) return;
    final value = double.tryParse(_longitude.text.trim());
    if (value == null || value < -180 || value > 180) {
      _setError('lng', '请输入 -180 到 180 之间的经度');
      return;
    }
    _controller.updateShotOverrides((o) => o.longitude = value);
    _syncOffset(_longitudeOffset, value, _base.longitude);
    _setError('lng', null);
  }

  void _onLatitudeOffset() {
    if (_syncing || !widget.enabled) return;
    final base = _base.latitude;
    if (base == null) {
      _setError('latOffset', '暂无真实定位，请直接编辑纬度');
      return;
    }
    final delta = double.tryParse(_latitudeOffset.text.trim());
    if (delta == null) {
      _setError('latOffset', '请输入纬度偏差数值');
      return;
    }
    final value = base + delta;
    if (value < -90 || value > 90) {
      _setError('latOffset', '叠加后的纬度超出 -90 到 90');
      return;
    }
    _controller.updateShotOverrides((o) => o.latitude = value);
    _setText(_latitude, value.toStringAsFixed(6));
    _setError('latOffset', null);
  }

  void _onLongitudeOffset() {
    if (_syncing || !widget.enabled) return;
    final base = _base.longitude;
    if (base == null) {
      _setError('lngOffset', '暂无真实定位，请直接编辑经度');
      return;
    }
    final delta = double.tryParse(_longitudeOffset.text.trim());
    if (delta == null) {
      _setError('lngOffset', '请输入经度偏差数值');
      return;
    }
    final value = base + delta;
    if (value < -180 || value > 180) {
      _setError('lngOffset', '叠加后的经度超出 -180 到 180');
      return;
    }
    _controller.updateShotOverrides((o) => o.longitude = value);
    _setText(_longitude, value.toStringAsFixed(6));
    _setError('lngOffset', null);
  }

  void _onAltitude() {
    if (_syncing || !widget.enabled) return;
    final value = double.tryParse(_altitude.text.trim());
    if (value == null) {
      _setError('altitude', '请输入数字');
      return;
    }
    _controller.updateShotOverrides((o) => o.altitude = value);
    _setError('altitude', null);
  }

  void _onAccuracy() {
    if (_syncing || !widget.enabled) return;
    final value = double.tryParse(_accuracy.text.trim());
    if (value == null || value < 0) {
      _setError('accuracy', '请输入不小于 0 的数字');
      return;
    }
    _controller.updateShotOverrides((o) => o.accuracy = value);
    _setError('accuracy', null);
  }

  void _setError(String key, String? value) {
    if (_errors[key] == value) return;
    setState(() => _errors[key] = value);
  }

  void _setText(TextEditingController controller, String value) {
    _syncing = true;
    controller.text = value;
    _syncing = false;
  }

  void _syncOffset(
    TextEditingController controller,
    double effective,
    double? base,
  ) {
    _setText(
      controller,
      base == null ? '' : (effective - base).toStringAsFixed(6),
    );
  }

  void _fillFromCurrent() {
    final overrides = _controller.shotOverrides;
    _syncing = true;
    _title.text = overrides.templateName ?? _base.templateName;
    _time.text = formatDateTimeDashes(overrides.time ?? _base.time);
    _project.text = overrides.project ?? _base.project;
    _address.text = overrides.address ?? _base.address;
    _latitude.text = _fixed6(overrides.latitude ?? _base.latitude);
    _longitude.text = _fixed6(overrides.longitude ?? _base.longitude);
    _latitudeOffset.text = _offsetText(
      overrides.latitude ?? _base.latitude,
      _base.latitude,
    );
    _longitudeOffset.text = _offsetText(
      overrides.longitude ?? _base.longitude,
      _base.longitude,
    );
    _altitude.text = _plainNumber(overrides.altitude ?? _base.altitude);
    _accuracy.text = _plainNumber(overrides.accuracy ?? _base.accuracy);
    _weather.text = overrides.weather ?? _base.weather;
    _remark.text = overrides.remark ?? _base.remark;
    _syncing = false;
  }

  String _fixed6(double? value) =>
      value == null ? '' : value.toStringAsFixed(6);

  String _offsetText(double? effective, double? base) {
    if (effective == null || base == null) return '';
    return (effective - base).toStringAsFixed(6);
  }

  String _plainNumber(double? value) {
    if (value == null) return '';
    final fixed = value.toStringAsFixed(2);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void _resetToReal() {
    _controller.clearShotOverrides();
    _base = _controller.buildWatermarkData(
      time: DateTime.now(),
      applyOverrides: false,
    );
    _fillFromCurrent();
    setState(() => _errors.clear());
  }

  @override
  Widget build(BuildContext context) {
    final isYuanDao = _base.isYuanDao;
    final projectLabel = fieldLabel(FieldKey.project, isYuanDao: isYuanDao);
    final locationText = _base.latitude != null && _base.longitude != null
        ? '真实定位：${formatLatitude(_base.latitude)}  ${formatLongitude(_base.longitude)}'
        : '真实定位暂未取得，可直接编辑经纬度';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.enabled)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              '开启水印编辑后，下面的字段才可以修改。',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                height: 1.5,
              ),
            ),
          ),
        _sectionTitle('水印文字'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isYuanDao) ...[
                _field('水印标题', _title, error: null, enabled: widget.enabled),
                const SizedBox(height: 12),
              ],
              _field(
                '拍摄时间',
                _time,
                hint: 'YYYY-MM-DD HH:mm:ss',
                error: _errors['time'],
                enabled: widget.enabled,
              ),
              const SizedBox(height: 12),
              _field(
                projectLabel,
                _project,
                error: null,
                enabled: widget.enabled,
              ),
              const SizedBox(height: 12),
              _field(
                '详细地址',
                _address,
                error: null,
                maxLines: 2,
                enabled: widget.enabled,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      '天气',
                      _weather,
                      error: null,
                      enabled: widget.enabled,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      '备注',
                      _remark,
                      error: null,
                      maxLines: 2,
                      enabled: widget.enabled,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle('位置数据'),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            locationText,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.muted,
              height: 1.5,
            ),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      '经度',
                      _longitude,
                      suffixText: '°',
                      error: _errors['lng'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      '纬度',
                      _latitude,
                      suffixText: '°',
                      error: _errors['lat'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      '经度偏差',
                      _longitudeOffset,
                      suffixText: '°',
                      error: _errors['lngOffset'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      '纬度偏差',
                      _latitudeOffset,
                      suffixText: '°',
                      error: _errors['latOffset'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 12),
                child: Text(
                  '偏差相对打开编辑页时的真实定位计算，可正可负。',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.faint,
                    height: 1.5,
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      '海拔',
                      _altitude,
                      suffixText: 'm',
                      error: _errors['altitude'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      '定位精度',
                      _accuracy,
                      suffixText: 'm',
                      error: _errors['accuracy'],
                      keyboardType: _numberKeyboard,
                      formatters: _numberFormatters,
                      enabled: widget.enabled,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppButton(
          label: '恢复真实数据',
          icon: Icons.refresh,
          ghost: true,
          block: true,
          onPressed: widget.enabled ? _resetToReal : null,
        ),
      ],
    );
  }

  static const TextInputType _numberKeyboard = TextInputType.numberWithOptions(
    decimal: true,
    signed: true,
  );
  static final List<TextInputFormatter> _numberFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-+]')),
  ];

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    required String? error,
    required bool enabled,
    String? hint,
    String? suffixText,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          style: const TextStyle(fontSize: 14, color: AppColors.text),
          decoration: InputDecoration(
            hintText: hint,
            errorText: error,
            suffixText: suffixText,
          ),
        ),
      ],
    );
  }
}
