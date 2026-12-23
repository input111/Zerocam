import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/app_template.dart';
import '../models/video_capture.dart';
import '../models/watermark_data.dart';
import '../navigation/route_observer.dart';
import '../services/app_controller.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_toast.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';
import '../widgets/watermark_overlay.dart';
import '../widgets/watermark_settings_sheet.dart';

enum _CaptureMode { photo, video }

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with RouteAware {
  late final AppController _controller;
  late final int _cameraLease;
  ModalRoute<dynamic>? _subscribedRoute;
  Timer? _ticker;
  bool _capturing = false;
  bool _flash = false;
  bool _holdCameraForSheet = false;
  _CaptureMode _mode = _CaptureMode.photo;
  bool _recording = false;
  bool _videoBusy = false;
  DateTime? _recordingStartedAt;
  CaptureSnapshot? _videoDraft;

  @override
  void initState() {
    super.initState();
    _controller = AppScope.read(context);
    _cameraLease = _controller.claimCameraLease();
    _startTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_controller.cameraReady &&
          !_controller.cameraInitializing &&
          _controller.cameraError == null) {
        _controller.initializeCamera();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && !identical(route, _subscribedRoute)) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      appRouteObserver.subscribe(this, route);
      _subscribedRoute = route;
    }
  }

  @override
  void didPushNext() {
    if (_holdCameraForSheet) return;
    _stopTicker();
    unawaited(_controller.releaseCameraForLease(_cameraLease));
  }

  @override
  void didPopNext() {
    _startTicker();
    if (!_controller.cameraReady && !_controller.cameraInitializing) {
      unawaited(_controller.initializeCamera());
    }
  }

  @override
  void dispose() {
    _stopTicker();
    appRouteObserver.unsubscribe(this);
    unawaited(_controller.releaseCameraForLease(_cameraLease));
    super.dispose();
  }

  void _startTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  bool _blockIfRecording() {
    if (_recording || _videoBusy) {
      showAppToast('录像中，请先结束录像');
      return true;
    }
    return false;
  }

  Future<void> _toggleFlash(AppController controller) async {
    if (_blockIfRecording()) return;
    final next = !controller.flashAuto;
    await controller.setFlashAuto(next);
    if (mounted) {
      showAppToast(next ? '闪光灯已开启' : '闪光灯已关闭');
    }
  }

  Future<void> _retryCamera(AppController controller) async {
    await controller.initializeCamera();
    if (!mounted) return;
    if (controller.cameraReady) {
      showAppToast('相机已就绪');
    } else if (controller.cameraError != null) {
      showAppToast(controller.cameraError!);
    }
  }

  Future<void> _capture(AppController controller) async {
    if (_capturing || _recording || _videoBusy || _mode != _CaptureMode.photo) {
      return;
    }
    if (!controller.cameraReady) {
      showAppToast('相机未就绪，请点击右上角重试');
      return;
    }

    setState(() {
      _capturing = true;
      _flash = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _flash = false);
    });

    try {
      // 快门按下的一刻先冻结时间、坐标、精度、地址和当前模板字段。
      final draft = controller.buildCaptureSnapshot(imagePath: '');
      final picture = await controller.takePicture();
      final imagePath = await controller.persistCapture(picture);
      final snapshot = CaptureSnapshot(
        watermark: draft.watermark,
        timeOffsetSeconds: draft.timeOffsetSeconds,
        imagePath: imagePath,
        positionTimestamp: draft.positionTimestamp,
      );
      await controller.setLastCapture(snapshot);
      controller.clearShotOverrides();
      if (!mounted) return;
      await Navigator.of(context).pushNamed('/result', arguments: snapshot);
    } on CameraException catch (error) {
      showAppToast('拍照失败：${error.description ?? error.code}');
    } catch (_) {
      showAppToast('拍照失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  void _setMode(_CaptureMode mode) {
    if (_mode == mode) return;
    if (_recording || _videoBusy) {
      showAppToast('录像中，请先结束录像');
      return;
    }
    if (_capturing) return;
    setState(() => _mode = mode);
  }

  String _recordingElapsedLabel() {
    final started = _recordingStartedAt;
    if (started == null) return '00:00';
    final elapsed = DateTime.now().difference(started);
    final minutes = elapsed.inMinutes;
    final seconds = elapsed.inSeconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _startRecording(AppController controller) async {
    if (_recording || _videoBusy || _capturing) return;
    if (!controller.cameraReady) {
      showAppToast('相机未就绪，请点击右上角重试');
      return;
    }
    final camera = controller.cameraController;
    if (camera == null || !camera.value.isInitialized) {
      showAppToast('相机未就绪，请稍后重试');
      return;
    }
    // 与拍照一样，按下开始录像时就冻结时间、位置、地址和当前水印内容。
    final draft = controller.buildCaptureSnapshot(imagePath: '');
    setState(() => _videoBusy = true);
    try {
      await camera.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _videoBusy = false;
        _recording = true;
        _recordingStartedAt = DateTime.now();
        _videoDraft = draft;
      });
    } on CameraException catch (error) {
      if (mounted) setState(() => _videoBusy = false);
      showAppToast('开始录像失败：${error.description ?? error.code}');
    } catch (_) {
      if (mounted) setState(() => _videoBusy = false);
      showAppToast('开始录像失败，请稍后重试');
    }
  }

  Future<void> _stopRecording(AppController controller) async {
    if (!_recording || _videoBusy) return;
    final camera = controller.cameraController;
    if (camera == null) {
      showAppToast('相机已断开，请重试');
      return;
    }
    setState(() => _videoBusy = true);
    final draft = _videoDraft;
    final startedAt = _recordingStartedAt;
    try {
      final file = await camera.stopVideoRecording();
      final rawPath = await controller.persistRawVideo(file);
      final duration = startedAt == null
          ? Duration.zero
          : DateTime.now().difference(startedAt);
      final snapshot = draft ?? controller.buildCaptureSnapshot(imagePath: '');
      if (!mounted) return;
      setState(() {
        _recording = false;
        _videoBusy = false;
        _recordingStartedAt = null;
        _videoDraft = null;
      });
      controller.clearShotOverrides();
      await Navigator.of(context).pushNamed(
        '/video-result',
        arguments: VideoCaptureRequest(
          rawVideoPath: rawPath,
          snapshot: snapshot,
          duration: duration,
        ),
      );
    } on CameraException catch (error) {
      if (mounted) {
        setState(() {
          _recording = false;
          _videoBusy = false;
          _recordingStartedAt = null;
          _videoDraft = null;
        });
      }
      showAppToast('结束录像失败：${error.description ?? error.code}');
    } catch (_) {
      if (mounted) {
        setState(() {
          _recording = false;
          _videoBusy = false;
          _recordingStartedAt = null;
          _videoDraft = null;
        });
      }
      showAppToast('保存录像失败，请稍后重试');
    }
  }

  Future<void> _onShutter(AppController controller) async {
    if (_videoBusy || _capturing) return;
    if (_mode == _CaptureMode.photo) {
      await _capture(controller);
      return;
    }
    if (_recording) {
      await _stopRecording(controller);
    } else {
      await _startRecording(controller);
    }
  }

  void _openPrecision() {
    if (_blockIfRecording()) return;
    Navigator.of(context).pushNamed('/precision');
  }

  void _openTemplates() {
    if (_blockIfRecording()) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/templates', (route) => false);
  }

  void _openLast(AppController controller) {
    if (_blockIfRecording()) return;
    final snapshot = controller.lastCapture;
    if (snapshot == null ||
        snapshot.imagePath.isEmpty ||
        !File(snapshot.imagePath).existsSync()) {
      showAppToast('还没有拍摄记录');
      return;
    }
    Navigator.of(context).pushNamed('/result', arguments: snapshot);
  }

  Future<void> _openWatermarkSettings() async {
    if (_capturing || _videoBusy || _recording) return;
    // 水印设置是底部弹层，不需要释放相机；只让弹层本身拦截路由回调。
    _holdCameraForSheet = true;
    try {
      await showWatermarkSettingsSheet(context, _controller);
    } finally {
      _holdCameraForSheet = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final template = controller.active.definition;
    final liveData = controller.buildWatermarkData(
      time: DateTime.now(),
      applyOverrides: true,
    );

    return AppScaffold(
      child: Column(
        children: [
          _buildHeader(controller),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: AspectRatio(
                  // 取景框、照片、视频统一 3:4：取景时居中裁切，
                  // 拍照/录像后按同一比例落盘，避免预览与成片不一致。
                  aspectRatio: 3 / 4,
                  child: _buildViewfinder(controller, template, liveData),
                ),
              ),
            ),
          ),
          _buildLockBar(controller),
          _buildModeSelector(),
          _buildShutterRow(controller, template),
          const AppTabBar(activeIndex: 0),
        ],
      ),
    );
  }

  Widget _buildHeader(AppController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const BrandMark(),
            const SizedBox(width: 8),
            const Text(
              '零点相机',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  button: true,
                  label: '切换水印模板',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: HapticService.wrap(_openTemplates),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              controller.active.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 1),
                          const Icon(
                            Icons.expand_more,
                            size: 15,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AppIconButton(
              icon: Icons.bolt,
              tooltip: '闪光灯',
              color: controller.flashAuto ? AppColors.accent : AppColors.text,
              onPressed: () => _toggleFlash(controller),
            ),
            AppIconButton(
              icon: Icons.location_on_outlined,
              tooltip: '定位与时间',
              onPressed: _openPrecision,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewfinder(
    AppController controller,
    TemplateDefinition template,
    WatermarkData liveData,
  ) {
    final camera = controller.cameraController;
    final accuracy = controller.accuracy;
    final locationLabel = controller.locationReady
        ? controller.locationUsingCache
              ? '缓存定位 ${formatAccuracy(accuracy)}'
              : '${accuracy != null && accuracy <= 20 ? '高精度定位' : '定位'} '
                    '${formatAccuracy(accuracy)}'
        : controller.locationError != null
        ? '定位未就绪'
        : '正在定位…';

    final overlayData = _recording && _videoDraft != null
        ? _videoDraft!.watermark
        : liveData;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.photoBackdrop,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.photo,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (camera != null && camera.value.isInitialized)
            _CameraPreviewFill(controller: camera)
          else
            Image.asset(
              template.photoAsset,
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
          const PhotoScrim(),
          Positioned.fill(
            child: WatermarkOverlay(
              data: overlayData,
              onTap: _recording || _videoBusy || _capturing
                  ? null
                  : _openWatermarkSettings,
            ),
          ),
          Positioned(
            top: 14,
            left: 14,
            child: _StatusPill(
              label: locationLabel,
              leadingDot: true,
              muted: !controller.locationReady,
            ),
          ),
          if (!controller.cameraReady)
            Positioned(
              top: 14,
              right: 14,
              child: _StatusPill(
                label: controller.cameraInitializing ? '相机准备中…' : '重试相机',
                icon: controller.cameraInitializing ? null : Icons.refresh,
                muted: true,
                onTap: controller.cameraInitializing
                    ? null
                    : () => _retryCamera(controller),
              ),
            )
          else if (_recording)
            Positioned(
              top: 14,
              right: 14,
              child: _StatusPill(
                label: '录像 ${_recordingElapsedLabel()}',
                leadingDot: true,
                dotColor: AppColors.danger,
              ),
            ),
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _flash ? 1 : 0,
              duration: const Duration(milliseconds: 120),
              child: const ColoredBox(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockBar(AppController controller) {
    final String title;
    final String detail;
    if (controller.locationReady) {
      title = '定位已更新';
      detail =
          '${formatAccuracy(controller.accuracy)} · 时间偏差 ${formatTimeOffset(controller.timeOffsetSeconds)}';
    } else if (controller.locationError != null) {
      title = '定位未就绪';
      detail = '点击查看定位设置';
    } else {
      title = '正在定位';
      detail = '等待获得位置后开始记录';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Semantics(
        button: true,
        label: '查看定位与时间',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: HapticService.wrap(_openPrecision),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(color: AppColors.accentSoft, spreadRadius: 3),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    final locked = _recording || _videoBusy;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ModeTab(
          label: '照片',
          active: _mode == _CaptureMode.photo,
          onTap: locked ? null : () => _setMode(_CaptureMode.photo),
        ),
        const SizedBox(width: 16),
        _ModeTab(
          label: '录像',
          active: _mode == _CaptureMode.video,
          onTap: locked ? null : () => _setMode(_CaptureMode.video),
        ),
      ],
    );
  }

  Widget _buildShutterRow(
    AppController controller,
    TemplateDefinition template,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 4, 40, 8),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _SideControl(
                label: '最近',
                onTap: () => _openLast(controller),
                top: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: AppColors.line),
                    boxShadow: AppShadows.card,
                    color: AppColors.surface3,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _recentThumb(controller, template),
                ),
              ),
            ),
          ),
          _ShutterButton(
            busy: _capturing || _videoBusy,
            videoMode: _mode == _CaptureMode.video,
            recording: _recording,
            onTap: () => _onShutter(controller),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: _SideControl(
                label: '模板',
                onTap: _openTemplates,
                top: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: AppColors.line),
                    boxShadow: AppShadows.card,
                  ),
                  child: const Icon(
                    Icons.grid_view_outlined,
                    size: 21,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentThumb(AppController controller, TemplateDefinition template) {
    final snapshot = controller.lastCapture;
    if (snapshot != null &&
        snapshot.imagePath.isNotEmpty &&
        File(snapshot.imagePath).existsSync()) {
      return Image.file(
        File(snapshot.imagePath),
        fit: BoxFit.cover,
        cacheWidth: 160,
        errorBuilder: (_, _, _) => Image.asset(
          template.photoAsset,
          fit: BoxFit.cover,
          cacheWidth: 160,
        ),
      );
    }
    return Image.asset(template.photoAsset, fit: BoxFit.cover, cacheWidth: 160);
  }
}

class _CameraPreviewFill extends StatelessWidget {
  const _CameraPreviewFill({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final preview = controller.value.previewSize;
    if (preview == null) {
      return const ColoredBox(color: AppColors.photoBackdrop);
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: preview.height,
          height: preview.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    this.leadingDot = false,
    this.icon,
    this.muted = false,
    this.onTap,
    this.dotColor,
  });

  final String label;
  final bool leadingDot;
  final IconData? icon;
  final bool muted;
  final VoidCallback? onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final foreground = muted ? AppColors.muted : AppColors.text;
    final dot = dotColor ?? AppColors.accent;
    return Semantics(
      button: onTap != null,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: HapticService.wrap(onTap),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xEBFFFFFF),
            borderRadius: BorderRadius.circular(999),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingDot) ...[
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: dot.withValues(alpha: 0.2),
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (icon != null) ...[
                Icon(icon, size: 13, color: foreground),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: foreground,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    required this.busy,
    required this.videoMode,
    required this.recording,
    required this.onTap,
  });

  final bool busy;
  final bool videoMode;
  final bool recording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = videoMode ? (recording ? '停止录像' : '开始录像') : '拍照';
    final accent = videoMode ? AppColors.danger : AppColors.text;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: busy ? null : HapticService.wrap(onTap),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surface,
            border: Border.all(color: accent, width: 2),
            boxShadow: AppShadows.card,
          ),
          child: Center(
            child: busy
                ? SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  )
                : videoMode
                ? (recording
                      ? Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        )
                      : Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.danger,
                          ),
                        ))
                : Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.text,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      selected: active,
      label: '切换到$label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: HapticService.wrap(onTap),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? AppColors.accent : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _SideControl extends StatelessWidget {
  const _SideControl({
    required this.label,
    required this.top,
    required this.onTap,
  });

  final String label;
  final Widget top;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: HapticService.wrap(onTap),
        child: SizedBox(
          width: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              top,
              const SizedBox(height: 5),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
