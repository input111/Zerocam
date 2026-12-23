import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../models/video_capture.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_toast.dart';
import '../widgets/common.dart';
import '../widgets/watermark_overlay.dart';

/// 带水印录像的处理与结果页：先把当前水印层渲染成透明 PNG，
/// 再用 FFmpeg 烧录到视频里，最后提供播放、保存相册和分享。
class VideoResultScreen extends StatefulWidget {
  const VideoResultScreen({
    super.key,
    required this.request,
    this.title = '录像结果',
    this.retakeLabel = '重新拍摄',
    this.deleteRawAfter = true,
  });

  final VideoCaptureRequest request;
  final String title;
  final String retakeLabel;

  /// 相机拍摄的临时原始录像可在合成后删除；从相册导入的裁剪副本需要保留以便重新生成。
  final bool deleteRawAfter;

  @override
  State<VideoResultScreen> createState() => _VideoResultScreenState();
}

class _VideoResultScreenState extends State<VideoResultScreen> {
  final GlobalKey _overlayKey = GlobalKey();
  final GlobalKey _shareButtonKey = GlobalKey();

  VideoPlayerController? _rawController;
  VideoPlayerController? _finalController;
  String? _finalPath;
  String? _error;
  bool _started = false;
  bool _saving = false;
  bool _saved = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _rawController?.dispose();
    _finalController?.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    if (_started) return;
    _started = true;
    if (!File(widget.request.rawVideoPath).existsSync()) {
      if (mounted) {
        setState(() => _error = '录像文件不存在，请重新拍摄');
      }
      return;
    }
    final raw = VideoPlayerController.file(File(widget.request.rawVideoPath));
    _rawController = raw;
    try {
      await raw.initialize();
      if (!mounted) return;
      setState(() {});
      // 等水印层完成布局与绘制后，再截成透明 PNG。
      await WidgetsBinding.instance.endOfFrame;
      await _process();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = '无法打开录像文件，请重新拍摄');
    }
  }

  Future<void> _process() async {
    final raw = _rawController;
    if (raw == null || !raw.value.isInitialized) return;
    File? overlayFile;
    try {
      final videoSize = raw.value.size;
      var targetWidth = 1080;
      if (videoSize.width > 0 && videoSize.height > 0) {
        targetWidth = math.min(1080, videoSize.width.round());
      }
      targetWidth = targetWidth.clamp(240, 1080).toInt();
      if (targetWidth.isOdd) targetWidth -= 1;
      final overlayBytes = await _captureOverlay(targetWidth);
      if (overlayBytes == null || overlayBytes.isEmpty) {
        throw StateError('水印层渲染失败');
      }
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final tempDirectory = await getTemporaryDirectory();
      overlayFile = File('${tempDirectory.path}/zerocam_overlay_$stamp.png');
      await overlayFile.writeAsBytes(overlayBytes, flush: true);

      final documents = await getApplicationDocumentsDirectory();
      final videoDirectory = Directory('${documents.path}/videos');
      if (!await videoDirectory.exists()) {
        await videoDirectory.create(recursive: true);
      }
      final outputPath = '${videoDirectory.path}/zerocam_$stamp.mp4';

      final encoded = await _encodeVideo(
        rawPath: widget.request.rawVideoPath,
        overlayPath: overlayFile.path,
        outputPath: outputPath,
        targetWidth: targetWidth,
      );
      if (!encoded) {
        throw StateError('水印烧录失败');
      }

      final finalController = VideoPlayerController.file(File(outputPath));
      await finalController.initialize();
      if (!mounted) {
        await finalController.dispose();
        return;
      }
      final oldRaw = _rawController;
      setState(() {
        _finalController = finalController;
        _finalPath = outputPath;
        _error = null;
        _rawController = null;
      });
      await oldRaw?.dispose();
      if (widget.deleteRawAfter) {
        await _safeDelete(File(widget.request.rawVideoPath));
      }
      await _safeDelete(overlayFile);
    } catch (_) {
      if (overlayFile != null) await _safeDelete(overlayFile);
      if (!mounted) return;
      setState(() => _error = '录像水印合成失败，请重新拍摄');
    }
  }

  Future<Uint8List?> _captureOverlay(int targetWidth) async {
    final renderObject = _overlayKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary ||
        !renderObject.hasSize ||
        renderObject.size.width <= 0) {
      return null;
    }
    final pixelRatio = (targetWidth / renderObject.size.width)
        .clamp(1.0, 6.0)
        .toDouble();
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<bool> _encodeVideo({
    required String rawPath,
    required String overlayPath,
    required String outputPath,
    required int targetWidth,
  }) async {
    // Android 端采用 FFmpeg 自带的 MPEG-4 编码器，避免部分机型/模拟器的
    // MediaCodec 硬件编码器在带 overlay 滤镜时卡死；iOS 使用系统 VideoToolbox。
    final encoders = Platform.isIOS
        ? const ['h264_videotoolbox', 'mpeg4']
        : const ['mpeg4'];
    final filter =
        '[0:v]scale=$targetWidth:-2:flags=lanczos,setsar=1[base];'
        '[1:v]scale=$targetWidth:-2[wm];'
        '[base][wm]overlay=0:0:format=auto,format=yuv420p[v]';
    // 短视频给 20 秒；长视频按比例放宽。硬件编码器在个别设备/模拟器上会卡住，
    // 超时后取消会话并自动回退到软件 MPEG-4，避免结果页无限等待。
    final timeoutSeconds = (widget.request.duration.inSeconds * 2 + 20)
        .clamp(20, 600)
        .toInt();
    for (final encoder in encoders) {
      final output = File(outputPath);
      if (await output.exists()) {
        await output.delete();
      }
      final codecArgs = encoder == 'mpeg4'
          ? '-c:v mpeg4 -q:v 3'
          : '-c:v $encoder -b:v 4M';
      final command =
          '-y -hide_banner -loglevel error -filter_threads 2 -threads 2 '
          '-i ${_quote(rawPath)} -i ${_quote(overlayPath)} '
          // 相机插件在部分 Android 机型上录的是 AMR-NB 音频，MP4 不能直接
          // 封装该编码，因此这里统一转成 AAC；没有音轨时该参数不会生效。
          '-filter_complex "$filter" -map "[v]" -map 0:a? '
          '-c:a aac -b:a 96k -ar 44100 '
          '$codecArgs -movflags +faststart ${_quote(outputPath)}';
      try {
        final completer = Completer<FFmpegSession>();
        final started = await FFmpegKit.executeAsync(command, (session) {
          if (!completer.isCompleted) completer.complete(session);
        });
        final FFmpegSession completed;
        try {
          completed = await completer.future.timeout(
            Duration(seconds: timeoutSeconds),
          );
        } on TimeoutException {
          debugPrint('视频水印合成超时（$encoder），切换下一个编码器');
          await FFmpegKit.cancel(started.getSessionId());
          await Future<void>.delayed(const Duration(milliseconds: 500));
          if (await output.exists()) await output.delete();
          continue;
        }
        final returnCode = await completed.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          if (await output.exists() && await output.length() > 0) {
            return true;
          }
        } else {
          final logs = await completed.getOutput();
          debugPrint('视频水印合成失败（$encoder）：$logs');
        }
      } catch (error) {
        debugPrint('视频水印合成异常（$encoder）：$error');
      }
    }
    return false;
  }

  String _quote(String path) => "'${path.replaceAll("'", "'\\''")}'";

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清理临时文件失败不影响成片。
    }
  }

  Future<void> _saveToGallery() async {
    if (_saving || _saved) return;
    final path = _finalPath;
    if (path == null) return;
    setState(() => _saving = true);
    try {
      final hasPermission = await Gal.hasPermission(toAlbum: true);
      if (!hasPermission) {
        final granted = await Gal.requestPermission(toAlbum: true);
        if (!granted) {
          if (mounted) showAppToast('需要相册权限才能保存视频');
          return;
        }
      }
      await Gal.putVideo(path, album: '零点相机');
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
    final path = _finalPath;
    if (path == null) return;
    final anchorBox = _shareButtonKey.currentContext?.findRenderObject();
    final origin = anchorBox is RenderBox && anchorBox.hasSize
        ? anchorBox.localToGlobal(Offset.zero) & anchorBox.size
        : null;
    setState(() => _sharing = true);
    try {
      final watermark = widget.request.snapshot.watermark;
      final address = watermark.address.isEmpty ? '地址暂未解析' : watermark.address;
      await SharePlus.instance.share(
        ShareParams(
          title: '零点相机 · ${watermark.templateName}',
          text:
              '${formatDateDots(watermark.time)} ${formatClockSeconds(watermark.time)} · $address\n'
              '${formatCoordinatesInline(watermark.latitude, watermark.longitude)} · ${formatAccuracy(watermark.accuracy)}',
          files: [XFile(path)],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) showAppToast('分享失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _leave() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil('/camera', (route) => false);
    }
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final done = _finalPath != null && _finalController != null;
    final error = _error;
    final rawReady = _rawController?.value.isInitialized ?? false;
    return AppScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: widget.title,
            onBack: _leave,
            trailing: done
                ? AppIconButton(
                    key: _shareButtonKey,
                    icon: Icons.share_outlined,
                    tooltip: '分享视频',
                    onPressed: _sharing ? null : _share,
                  )
                : null,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (done)
                    ..._buildDone()
                  else if (error != null)
                    ..._buildError(error)
                  else if (rawReady)
                    ..._buildProcessing()
                  else
                    const _VideoPlaceholder(
                      icon: Icons.hourglass_empty,
                      text: '正在准备录像…',
                      loading: true,
                    ),
                ],
              ),
            ),
          ),
          _buildBottom(done, error),
        ],
      ),
    );
  }

  List<Widget> _buildDone() {
    final controller = _finalController!;
    final snapshot = widget.request.snapshot;
    final watermark = snapshot.watermark;
    final address = watermark.address.isEmpty ? '暂未解析' : watermark.address;
    final duration = controller.value.duration;
    return [
      _VideoPlayerCard(controller: controller),
      const SizedBox(height: 16),
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.lock_outline, size: 20, color: AppColors.accent),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                  '水印中的时间、坐标、精度和地址已写入视频，不再随定位刷新改变。',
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
              label: '录像时长',
              children: [
                _DataValue(_formatDuration(duration)),
                _DataSub('带水印成片'),
              ],
            ),
            const AppDivider(),
            _DataRow(
              label: '时间偏差',
              children: [
                _DataValue(formatTimeOffset(snapshot.timeOffsetSeconds)),
                const _DataSub('定位时间比对'),
              ],
            ),
            const AppDivider(),
            _DataRow(
              label: '详细地址',
              children: [
                _DataValue(address),
                _DataSub(
                  watermark.address.isEmpty ? '可在定位与时间页补充' : '系统/OSM 地址解析',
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
                const _DataSub('录像开始时锁定'),
              ],
            ),
            const AppDivider(),
            _DataRow(
              label: '海拔',
              children: [_DataValue(formatAltitude(watermark.altitude))],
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
    ];
  }

  List<Widget> _buildProcessing() {
    final raw = _rawController!;
    return [
      _buildRawPreview(raw),
      const SizedBox(height: 16),
      const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.text,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '正在合成水印，请稍候…',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      const Text(
        '水印会直接烧录进视频，完成后可保存到相册或分享。',
        style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.55),
      ),
    ];
  }

  Widget _buildRawPreview(VideoPlayerController raw) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.photoBackdrop,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.photo,
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: raw.value.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoPlayer(raw),
            RepaintBoundary(
              key: _overlayKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const PhotoScrim(),
                  Positioned.fill(
                    child: WatermarkOverlay(
                      data: widget.request.snapshot.watermark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildError(String error) {
    return [
      _VideoPlaceholder(icon: Icons.error_outline, text: error),
      const SizedBox(height: 12),
      const Text(
        '原始录像仍保留在临时目录，重新录制一段即可继续使用水印录像。',
        style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.55),
      ),
    ];
  }

  Widget _buildBottom(bool done, String? error) {
    if (done) {
      return DecoratedBox(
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
                  onPressed: _leave,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (error != null) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.bg,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: AppButton(
            label: widget.retakeLabel,
            block: true,
            onPressed: _leave,
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                '正在合成带水印视频…',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            TextButton(
              onPressed: HapticService.wrap(_leave),
              child: const Text(
                '返回',
                style: TextStyle(fontSize: 12, color: AppColors.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoPlayerCard extends StatelessWidget {
  const _VideoPlayerCard({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.photoBackdrop,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.photo,
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final duration = value.duration;
            final position = value.position;
            return Stack(
              fit: StackFit.expand,
              children: [
                VideoPlayer(controller),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: HapticService.wrap(() {
                    if (value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }
                  }),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!value.isPlaying)
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0x7318181B),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 34,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00000000), Color(0x99000000)],
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: VideoProgressIndicator(
                                  controller,
                                  allowScrubbing: true,
                                  colors: const VideoProgressColors(
                                    playedColor: Colors.white,
                                    bufferedColor: Color(0x66FFFFFF),
                                    backgroundColor: Color(0x33FFFFFF),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${_formatTime(position)} / ${_formatTime(duration)}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _formatTime(Duration duration) {
    final seconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
  }
}

class _VideoPlaceholder extends StatelessWidget {
  const _VideoPlaceholder({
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
                textAlign: TextAlign.center,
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
