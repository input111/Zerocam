import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/watermark_data.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_toast.dart';
import '../widgets/common.dart';
import '../widgets/watermark_overlay.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.snapshot,
    this.title = '拍摄结果',
    this.retakeLabel = '重新拍摄',
    this.targetOutputWidth,
  });

  final CaptureSnapshot snapshot;

  /// 顶部标题；导入图片水印时使用“水印图片”。
  final String title;

  /// 返回按钮文案；导入图片时使用“返回编辑”。
  final String retakeLabel;

  /// 指定成片宽度（像素）；为空时保持相机结果的 4 倍预览宽度。
  final int? targetOutputWidth;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  final GlobalKey _shareButtonKey = GlobalKey();
  late final Future<Size> _imageSizeFuture;
  Uint8List? _cachedBytes;
  bool _saving = false;
  bool _saved = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _imageSizeFuture = _readImageSize(widget.snapshot.imagePath);
  }

  Future<Size> _readImageSize(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('图片文件不存在');
    }
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();
    codec.dispose();
    return size;
  }

  Future<Uint8List?> _watermarkedBytes() async {
    if (_cachedBytes != null) return _cachedBytes;
    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;
    var pixelRatio = 4.0;
    final targetWidth = widget.targetOutputWidth;
    if (targetWidth != null && renderObject.size.width > 0) {
      pixelRatio = (targetWidth / renderObject.size.width)
          .clamp(1.0, 8.0)
          .toDouble();
    }
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final bytes = data?.buffer.asUint8List();
    _cachedBytes = bytes;
    return bytes;
  }

  Future<void> _saveToGallery() async {
    if (_saving || _saved) return;
    setState(() => _saving = true);
    try {
      final bytes = await _watermarkedBytes();
      if (bytes == null) {
        if (mounted) showAppToast('成片尚未准备好');
        return;
      }
      await Gal.putImageBytes(
        bytes,
        album: '零点相机',
        name:
            'zerocam_${widget.snapshot.watermark.time.millisecondsSinceEpoch}',
      );
      if (!mounted) return;
      setState(() => _saved = true);
      showAppToast('已保存到相册');
    } catch (_) {
      if (mounted) showAppToast('保存失败，请检查相册权限');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    final anchorBox = _shareButtonKey.currentContext?.findRenderObject();
    final origin = anchorBox is RenderBox && anchorBox.hasSize
        ? anchorBox.localToGlobal(Offset.zero) & anchorBox.size
        : null;
    setState(() => _sharing = true);
    try {
      final bytes = await _watermarkedBytes();
      if (bytes == null) {
        if (mounted) showAppToast('成片尚未准备好');
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/zerocam_share_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      final watermark = widget.snapshot.watermark;
      final address = watermark.address.isEmpty ? '地址暂未解析' : watermark.address;
      await SharePlus.instance.share(
        ShareParams(
          title: '零点相机 · ${watermark.templateName}',
          text:
              '${formatDateDots(watermark.time)} ${formatClockSeconds(watermark.time)} · $address\n'
              '${formatCoordinatesInline(watermark.latitude, watermark.longitude)} · ${formatAccuracy(watermark.accuracy)}',
          files: [XFile(file.path)],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) showAppToast('分享失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil('/camera', (route) => false);
    }
  }

  void _retake() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      // 直接回到栈里已有的拍摄页，避免新建拍摄页时旧页面释放相机造成“相机卡住”。
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil('/camera', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final watermark = snapshot.watermark;
    final address = watermark.address.isEmpty ? '暂未解析' : watermark.address;

    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: widget.title,
            onBack: _goBack,
            trailing: AppIconButton(
              key: _shareButtonKey,
              icon: Icons.share_outlined,
              tooltip: '分享照片',
              onPressed: _sharing ? null : _share,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FutureBuilder<Size>(
                    future: _imageSizeFuture,
                    builder: (context, snapshotSize) {
                      if (snapshotSize.hasError) {
                        return _PhotoPlaceholder(
                          icon: Icons.image_not_supported_outlined,
                          text: '图片文件不可用，请重新拍摄',
                        );
                      }
                      if (!snapshotSize.hasData) {
                        return const _PhotoPlaceholder(
                          icon: Icons.hourglass_empty,
                          text: '正在准备照片…',
                          loading: true,
                        );
                      }
                      return _buildPhoto(snapshot, snapshotSize.data!);
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.lock_outline,
                          size: 20,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              '定位数据已锁定',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              '水印中的时间、坐标、精度和地址已写入照片，不再随定位刷新改变。',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    child: Column(
                      children: [
                        _DataRow(
                          label: '拍摄时间',
                          children: [
                            _DataValue(
                              '${formatDateDots(watermark.time)} ${formatClockSeconds(watermark.time)}',
                            ),
                            _DataSub('${weekdayZh(watermark.time)} · 本地时间'),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '时间偏差',
                          children: [
                            _DataValue(
                              formatTimeOffset(snapshot.timeOffsetSeconds),
                            ),
                            const _DataSub('定位时间比对'),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '详细地址',
                          children: [
                            _DataValue(address),
                            _DataSub(
                              watermark.address.isEmpty
                                  ? '可在定位与时间页补充'
                                  : '系统/OSM 地址解析',
                            ),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '经纬度',
                          children: [
                            _DataValue(formatLatitude(watermark.latitude)),
                            _DataValue(formatLongitude(watermark.longitude)),
                            const _DataSub('系统定位'),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '定位精度',
                          children: [
                            _DataValue(formatAccuracy(watermark.accuracy)),
                            const _DataSub('拍照瞬间锁定'),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '海拔',
                          children: [
                            _DataValue(formatAltitude(watermark.altitude)),
                          ],
                        ),
                        const AppDivider(),
                        _DataRow(
                          label: '水印模板',
                          children: [
                            _DataValue(watermark.templateName),
                            const _DataSub('按所选字段写入'),
                          ],
                        ),
                      ],
                    ),
                  ),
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
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: _saved ? '已保存到相册' : '保存到相册',
                      icon: _saved ? Icons.check : Icons.download_outlined,
                      block: true,
                      loading: _saving,
                      onPressed: _saveToGallery,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 116,
                    child: AppButton(
                      label: widget.retakeLabel,
                      ghost: true,
                      block: true,
                      onPressed: _retake,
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

  Widget _buildPhoto(CaptureSnapshot snapshot, Size imageSize) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.photoBackdrop,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.photo,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: RepaintBoundary(
          key: _boundaryKey,
          child: AspectRatio(
            aspectRatio: imageSize.width / imageSize.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(snapshot.imagePath),
                  fit: BoxFit.cover,
                  cacheWidth: 1600,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: AppColors.photoBackdrop),
                ),
                const PhotoScrim(),
                Positioned.fill(
                  child: WatermarkOverlay(data: snapshot.watermark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({
    required this.icon,
    required this.text,
    this.loading = false,
  });

  final IconData icon;
  final String text;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.line),
      ),
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.text,
                  ),
                )
              else
                Icon(icon, color: AppColors.muted, size: 28),
              const SizedBox(height: 10),
              Text(
                text,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _DataValue extends StatelessWidget {
  const _DataValue(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.right,
      style: const TextStyle(fontSize: 13, color: AppColors.text, height: 1.5),
    );
  }
}

class _DataSub extends StatelessWidget {
  const _DataSub(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.muted,
          height: 1.5,
        ),
      ),
    );
  }
}
