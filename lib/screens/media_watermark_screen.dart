import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../app_scope.dart';
import '../models/app_template.dart';
import '../models/video_capture.dart';
import '../models/watermark_data.dart';
import '../services/app_controller.dart';
import '../services/haptic_service.dart';
import '../services/media_watermark_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/common.dart';
import '../widgets/template_picker_sheet.dart';
import 'result_screen.dart';
import 'video_result_screen.dart';

enum MediaWatermarkKind { image, video }

/// 我的 → 高级功能 → 图片水印添加 / 视频水印添加。
///
/// 素材统一强制裁剪为 3:4；下方填写水印内容，生成后进入预览页保存。
class MediaWatermarkScreen extends StatefulWidget {
  const MediaWatermarkScreen({super.key, required this.kind});

  final MediaWatermarkKind kind;

  @override
  State<MediaWatermarkScreen> createState() => _MediaWatermarkScreenState();
}

class _MediaWatermarkScreenState extends State<MediaWatermarkScreen> {
  final ImagePicker _picker = ImagePicker();

  final TextEditingController _title = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _project = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _latitude = TextEditingController();
  final TextEditingController _longitude = TextEditingController();
  final TextEditingController _altitude = TextEditingController();
  final TextEditingController _accuracy = TextEditingController();
  final TextEditingController _weather = TextEditingController();
  final TextEditingController _remark = TextEditingController();

  late AppController _controller;
  String _templateId = 'official';
  Map<FieldKey, bool> _fieldVisible = {};
  bool _showTitle = true;
  String? _mediaPath;
  Duration? _videoDuration;
  bool _busy = false;

  bool get _isImage => widget.kind == MediaWatermarkKind.image;
  bool get _hasMedia => _mediaPath != null;
  bool get _canGenerate => _hasMedia && !_busy;

  @override
  void initState() {
    super.initState();
    _controller = AppScope.read(context);
    _templateId = _controller.active.templateId;
    _fieldVisible = _visibleFieldsFor(_templateId);
    _applyTemplateText(_templateId, preserveLocation: true);
    _time.text = _formatDateTimeInput(DateTime.now());
  }

  Map<FieldKey, bool> _visibleFieldsFor(String templateId) {
    final definition = templateById(templateId);
    return {
      for (final key in kFieldOrder)
        key: definition.defaultFields[key] ?? false,
    };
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
      _altitude,
      _accuracy,
      _weather,
      _remark,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  // ---------- 模板 ----------

  Future<void> _pickTemplate() async {
    if (_busy) return;
    final selected = await showTemplatePickerSheet(
      context,
      selectedId: _templateId,
    );
    if (selected == null || selected == _templateId) return;
    if (!mounted) return;
    setState(() {
      _templateId = selected;
      _fieldVisible = _visibleFieldsFor(selected);
      _showTitle = true;
    });
    _applyTemplateText(selected, preserveLocation: true);
  }

  void _applyTemplateText(String templateId, {required bool preserveLocation}) {
    final definition = templateById(templateId);
    final content = _controller.contentFor(templateId);
    _title.text = definition.name;
    _project.text = content.project;
    _weather.text = content.weather;
    _remark.text = content.remark;
    if (!preserveLocation) {
      _address.clear();
      _latitude.clear();
      _longitude.clear();
      _altitude.clear();
      _accuracy.clear();
    }
  }

  // ---------- 素材选择与强制裁剪 ----------

  Future<void> _pickMedia() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_isImage) {
        await _pickImage();
      } else {
        await _pickVideo();
      }
    } catch (error) {
      if (!mounted) return;
      showAppToast(
        error is FormatException ? error.message : '读取素材失败，请换一个文件重试',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    final cropped = await cropImageForWatermark(bytes);
    await _writeDraft(cropped, extension: 'jpg');
  }

  Future<void> _pickVideo() async {
    final picked = await _picker.pickVideo(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    final directory = await getTemporaryDirectory();
    final draftDir = Directory('${directory.path}/zerocam_media_watermark');
    if (!await draftDir.exists()) await draftDir.create(recursive: true);
    final outputPath =
        '${draftDir.path}/video_${DateTime.now().millisecondsSinceEpoch}.mp4';
    await cropVideoForWatermark(inputPath: picked.path, outputPath: outputPath);

    final video = VideoPlayerController.file(File(outputPath));
    Duration duration = Duration.zero;
    try {
      await video.initialize();
      duration = video.value.duration;
    } finally {
      await video.dispose();
    }
    if (!mounted) return;
    final old = _mediaPath;
    if (old != null && old != outputPath) {
      unawaited(_safeDelete(old));
    }
    setState(() {
      _mediaPath = outputPath;
      _videoDuration = duration;
    });
  }

  Future<void> _writeDraft(List<int> bytes, {required String extension}) async {
    final directory = await getTemporaryDirectory();
    final draftDir = Directory('${directory.path}/zerocam_media_watermark');
    if (!await draftDir.exists()) await draftDir.create(recursive: true);
    final path =
        '${draftDir.path}/image_${DateTime.now().millisecondsSinceEpoch}.$extension';
    await File(path).writeAsBytes(bytes, flush: true);
    if (!mounted) return;
    final old = _mediaPath;
    if (old != null && old != path) {
      unawaited(_safeDelete(old));
    }
    setState(() {
      _mediaPath = path;
      _videoDuration = null;
    });
  }

  Future<void> _safeDelete(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 临时文件清理失败不影响生成。
    }
  }

  // ---------- 当前信息 ----------

  void _fillCurrentInfo() {
    _time.text = _formatDateTimeInput(DateTime.now());
    if (!_controller.locationReady) {
      showAppToast('定位尚未就绪，已填入当前时间');
      return;
    }
    final latitude = _controller.latitude;
    final longitude = _controller.longitude;
    if (latitude != null) _latitude.text = latitude.toStringAsFixed(6);
    if (longitude != null) _longitude.text = longitude.toStringAsFixed(6);
    final altitude = _controller.altitude;
    if (altitude != null) _altitude.text = altitude.toStringAsFixed(1);
    final accuracy = _controller.accuracy;
    if (accuracy != null) _accuracy.text = accuracy.toStringAsFixed(1);
    final address = _controller.displayAddress.trim();
    if (address.isNotEmpty) _address.text = address;
    showAppToast(address.isEmpty ? '已填入当前定位；地址尚未解析，可手动补充' : '已填入当前位置信息');
  }

  // ---------- 生成 ----------

  Future<void> _generate() async {
    if (!_canGenerate) return;
    final path = _mediaPath;
    if (path == null) return;

    final time = DateTime.tryParse(_time.text.trim());
    if (time == null) {
      showAppToast('时间格式应为 YYYY-MM-DD HH:mm:ss');
      return;
    }

    double? latitude;
    double? longitude;
    try {
      latitude = _parseOptionalDouble(_latitude.text, '纬度');
      longitude = _parseOptionalDouble(_longitude.text, '经度');
      if ((latitude == null) != (longitude == null)) {
        throw const FormatException('经纬度需要同时填写或同时留空');
      }
      if (latitude != null && (latitude < -90 || latitude > 90)) {
        throw const FormatException('纬度需要在 -90 到 90 之间');
      }
      if (longitude != null && (longitude < -180 || longitude > 180)) {
        throw const FormatException('经度需要在 -180 到 180 之间');
      }
    } on FormatException catch (error) {
      showAppToast(error.message);
      return;
    }

    double? altitude;
    double? accuracy;
    try {
      altitude = _parseOptionalDouble(_altitude.text, '海拔');
      accuracy = _parseOptionalDouble(_accuracy.text, '定位精度');
      if (accuracy != null && accuracy < 0) {
        throw const FormatException('定位精度不能小于 0');
      }
    } on FormatException catch (error) {
      showAppToast(error.message);
      return;
    }

    final title = _title.text.trim().isEmpty
        ? templateById(_templateId).name
        : _title.text.trim();
    final project = _project.text.trim();
    final address = _address.text.trim();
    final weather = _weather.text.trim();
    final remark = _remark.text.trim();

    final fields = {
      FieldKey.time: _fieldVisible[FieldKey.time] == true,
      FieldKey.project:
          _fieldVisible[FieldKey.project] == true && project.isNotEmpty,
      FieldKey.address:
          _fieldVisible[FieldKey.address] == true && address.isNotEmpty,
      FieldKey.coords:
          _fieldVisible[FieldKey.coords] == true &&
          latitude != null &&
          longitude != null,
      FieldKey.altitude:
          _fieldVisible[FieldKey.altitude] == true && altitude != null,
      FieldKey.accuracy:
          _fieldVisible[FieldKey.accuracy] == true && accuracy != null,
      FieldKey.weather:
          _fieldVisible[FieldKey.weather] == true && weather.isNotEmpty,
      FieldKey.remark:
          _fieldVisible[FieldKey.remark] == true && remark.isNotEmpty,
    };

    final data = WatermarkData(
      templateId: _templateId,
      templateName: title,
      fields: fields,
      project: project,
      remark: remark,
      weather: weather,
      time: time,
      address: address,
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      accuracy: accuracy,
      showTitle: _showTitle,
    );
    final snapshot = CaptureSnapshot(
      watermark: data,
      timeOffsetSeconds: _controller.timeOffsetSeconds,
      imagePath: _isImage ? path : '',
      positionTimestamp: _controller.positionTimestamp,
    );

    if (_isImage) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            snapshot: snapshot,
            title: '水印图片',
            retakeLabel: '返回编辑',
            targetOutputWidth: kWatermarkImageWidth,
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoResultScreen(
          request: VideoCaptureRequest(
            rawVideoPath: path,
            snapshot: snapshot,
            duration: _videoDuration ?? Duration.zero,
          ),
          title: '水印视频',
          retakeLabel: '返回编辑',
          deleteRawAfter: false,
        ),
      ),
    );
  }

  double? _parseOptionalDouble(String raw, String name) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite) {
      throw FormatException('$name 请输入数字');
    }
    return value;
  }

  static String _formatDateTimeInput(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  static String _formatDuration(Duration duration) {
    final seconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${rest.toString().padLeft(2, '0')}';
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final template = templateById(_templateId);
    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: _isImage ? '图片水印' : '视频水印',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isImage
                        ? '选择一张图片，系统会强制裁剪为 3:4（1080×1440），再叠加水印。'
                        : '选择一个视频，系统会强制裁剪为 3:4（720×960），再叠加水印。',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildMediaCard(),
                  const SizedBox(height: 18),
                  _buildTemplateCard(template),
                  const SizedBox(height: 18),
                  _buildFieldsCard(),
                  const SizedBox(height: 18),
                  _buildOptionsCard(),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.bg,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: AppButton(
                label: _isImage ? '生成水印图片' : '生成水印视频',
                icon: Icons.auto_awesome,
                block: true,
                loading: _busy,
                onPressed: _canGenerate ? _generate : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaCard() {
    if (!_hasMedia) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 150),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: AppColors.line),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isImage
                        ? Icons.add_photo_alternate_outlined
                        : Icons.video_library_outlined,
                    size: 34,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _isImage ? '还没有选择图片' : '还没有选择视频',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: _isImage ? '选择图片' : '选择视频',
              icon: _isImage
                  ? Icons.photo_library_outlined
                  : Icons.video_library_outlined,
              ghost: true,
              block: true,
              loading: _busy,
              onPressed: _busy ? null : _pickMedia,
            ),
          ],
        ),
      );
    }

    final path = _mediaPath!;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  cacheWidth: 1080,
                  errorBuilder: (_, _, _) => const ColoredBox(
                    color: AppColors.photoBackdrop,
                    child: Center(
                      child: Icon(
                        Icons.image_not_supported_outlined,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.photoBackdrop,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.video_library_outlined,
                      size: 42,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '已裁剪为 3:4 · 720×960',
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    if (_videoDuration != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '时长 ${_formatDuration(_videoDuration!)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  _isImage ? '已强制裁剪为 3:4 · 1080×1440' : '已强制裁剪为 3:4 · 720×960',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : HapticService.wrap(_pickMedia),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  '重新选择',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard(TemplateDefinition template) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _busy ? null : HapticService.wrap(_pickTemplate),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                template.photoAsset,
                width: 46,
                height: 46,
                fit: BoxFit.cover,
                cacheWidth: 138,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: AppColors.photoBackdrop,
                  child: SizedBox(width: 46, height: 46),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '水印模板',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    template.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '更换',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.accent,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.faint),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldsCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '水印内容',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: '获取当前位置信息',
          icon: Icons.my_location,
          ghost: true,
          block: true,
          onPressed: _busy ? null : _fillCurrentInfo,
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _LabeledTextField(label: '水印标题', controller: _title),
              const SizedBox(height: 14),
              _LabeledTextField(
                label: '时间',
                controller: _time,
                hint: 'YYYY-MM-DD HH:mm:ss',
                keyboardType: TextInputType.datetime,
              ),
              const SizedBox(height: 14),
              _LabeledTextField(label: '项目 / 现场', controller: _project),
              const SizedBox(height: 14),
              _LabeledTextField(
                label: '详细地址',
                controller: _address,
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _LabeledTextField(
                      label: '纬度',
                      controller: _latitude,
                      hint: '-90 ~ 90',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LabeledTextField(
                      label: '经度',
                      controller: _longitude,
                      hint: '-180 ~ 180',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _LabeledTextField(
                      label: '海拔（米）',
                      controller: _altitude,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LabeledTextField(
                      label: '定位精度（米）',
                      controller: _accuracy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _LabeledTextField(label: '天气', controller: _weather),
              const SizedBox(height: 14),
              _LabeledTextField(label: '备注', controller: _remark, maxLines: 2),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionsCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '水印选项',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '关闭的字段不会写入水印；留空的内容也不会显示。',
          style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
        ),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
          child: Column(
            children: [
              _optionRow(
                '水印标题',
                _showTitle,
                (value) => setState(() => _showTitle = value),
              ),
              for (final key in kFieldOrder)
                _optionRow(
                  _optionLabel(key),
                  _fieldVisible[key] == true,
                  (value) => setState(() => _fieldVisible[key] = value),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _optionRow(String label, bool value, ValueChanged<bool> onChanged) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '显示$label',
              style: const TextStyle(fontSize: 13, color: AppColors.text),
            ),
          ),
          AppSwitch(
            value: value,
            semanticLabel: '显示$label',
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  String _optionLabel(FieldKey key) {
    switch (key) {
      case FieldKey.time:
        return '时间';
      case FieldKey.project:
        return '项目 / 现场';
      case FieldKey.address:
        return '详细地址';
      case FieldKey.coords:
        return '经纬度';
      case FieldKey.altitude:
        return '海拔';
      case FieldKey.accuracy:
        return '定位精度';
      case FieldKey.weather:
        return '天气';
      case FieldKey.remark:
        return '备注';
    }
  }
}

class _LabeledTextField extends StatelessWidget {
  const _LabeledTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          minLines: 1,
          style: const TextStyle(fontSize: 14, color: AppColors.text),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
          ),
        ),
      ],
    );
  }
}
