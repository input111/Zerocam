import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_template.dart';
import '../models/shot_overrides.dart';
import '../models/watermark_data.dart';
import '../utils/address_formatter.dart';
import 'storage_service.dart';

/// 应用级状态：相机、定位、地址解析、模板与拍照快照。
class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController(StorageService storage)
      : _storage = storage,
        active = storage.loadActive(),
        addressExtra = storage.loadAddressExtra(),
        lastCapture = storage.loadLastCapture(),
        advancedEnabled = storage.loadAdvancedEnabled(),
        _templateContent = storage.loadTemplateContents() {
    WidgetsBinding.instance.addObserver(this);
  }

  final StorageService _storage;
  final Map<String, TemplateContent> _templateContent;

  ActiveTemplate active;
  String addressExtra;
  CaptureSnapshot? lastCapture;
  bool advancedEnabled;
  ShotOverrides shotOverrides = ShotOverrides();

  Position? _position;
  DateTime? _receivedAt;
  double? _timeOffsetSeconds;
  double? _updateHz;
  DateTime? _lastPositionReceivedAt;
  bool _locationReady = false;
  bool _locationLoading = false;
  bool _locationSettingUp = false;
  String? _locationError;
  bool _highAccuracy = true;
  bool _realtime = true;
  StreamSubscription<Position>? _positionSub;

  String _baseAddress = '';
  double? _baseAddressLatitude;
  double? _baseAddressLongitude;
  bool _addressLoading = false;
  String? _addressError;
  bool _geocodingInFlight = false;
  DateTime? _lastGeocodeAt;
  double? _lastGeocodeLatitude;
  double? _lastGeocodeLongitude;

  CameraController? _camera;
  bool _cameraReady = false;
  bool _cameraInitializing = false;
  bool _flashAuto = false;
  int _cameraLease = 0;
  String? _cameraError;

  bool _initializing = false;
  bool _initialized = false;
  Future<void>? _initializeFuture;
  bool _cameraReadyBeforePause = false;

  // ---------- 只读状态 ----------

  bool get initializing => _initializing;
  bool get initialized => _initialized;
  bool get cameraReady => _cameraReady;
  bool get cameraInitializing => _cameraInitializing;
  bool get flashAuto => _flashAuto;
  String? get cameraError => _cameraError;
  CameraController? get cameraController => _camera;

  bool get locationReady => _locationReady;
  bool get locationLoading => _locationLoading;
  bool get locationSettingUp => _locationSettingUp;
  String? get locationError => _locationError;
  bool get highAccuracy => _highAccuracy;
  bool get realtime => _realtime;

  double? get latitude => _position?.latitude;
  double? get longitude => _position?.longitude;
  double? get accuracy => _position?.accuracy;
  double? get altitude {
    final position = _position;
    if (position == null || !position.hasAltitude) return null;
    return position.altitude;
  }

  DateTime? get positionTimestamp => _position?.timestamp;
  DateTime? get receivedAt => _receivedAt;
  double? get timeOffsetSeconds => _timeOffsetSeconds;
  double? get updateHz => _updateHz;

  String get baseAddress => _baseAddress;
  bool get addressLoading => _addressLoading;
  String? get addressError => _addressError;

  bool get addressReady => _baseAddress.isNotEmpty && !_baseAddressStale;

  bool get _baseAddressStale {
    final position = _position;
    final latitude = _baseAddressLatitude;
    final longitude = _baseAddressLongitude;
    if (position == null || latitude == null || longitude == null) return false;
    return _distanceMeters(
          latitude,
          longitude,
          position.latitude,
          position.longitude,
        ) >
        150;
  }

  /// 把经纬度反查到的地址与用户补充门牌拼在一起。没有地址时返回空串，由界面决定怎么显示。
  String get displayAddress {
    if (_baseAddressStale) {
      // 已经明显离开上次反查的位置，旧地址和附在旧地址上的门牌都不应再使用。
      return '';
    }
    if (_baseAddress.isNotEmpty) {
      return addressExtra.isEmpty
          ? _baseAddress
          : '$_baseAddress $addressExtra';
    }
    return addressExtra;
  }

  String get addressStatusText {
    if (_addressLoading) return '解析中…';
    if (addressReady) return '已完成';
    if (_addressError != null) return '解析失败';
    return '待解析';
  }

  bool get allReady =>
      _cameraReady && _locationReady && addressReady && !_addressLoading;

  // ---------- 启动自检 ----------

  Future<void> initialize() {
    if (_initializeFuture != null) return _initializeFuture!;
    final future = _doInitialize();
    _initializeFuture = future;
    return future;
  }

  Future<void> _doInitialize() async {
    _initializing = true;
    notifyListeners();
    await ensureOfficialDefaultTemplate();
    // 先启动定位流再做相机初始化：GNSS 搜星从更早的时间点开始，
    // 相机权限/初始化期间定位可以并行进行，不改变高精度要求。
    await initializeLocation();
    await initializeCamera();
    _initializing = false;
    _initialized = true;
    notifyListeners();
  }

  /// 1.1.0 起默认模板改为“零点相机官方”。老用户如果还停留在旧的
  /// ⚪道经纬度 默认模板，首次升级时切到官方模板；已经主动选过其他模板的保持不变。
  Future<void> ensureOfficialDefaultTemplate() async {
    if (_storage.loadOfficialDefaultSeeded()) return;
    if (active.templateId == 'yuandao') {
      active = defaultActiveTemplate();
      await _storage.saveActive(active);
      notifyListeners();
    }
    await _storage.saveOfficialDefaultSeeded(true);
  }

  // ---------- 相机 ----------

  Future<void> initializeCamera() async {
    if (_cameraReady || _cameraInitializing) return;
    _cameraInitializing = true;
    _cameraError = null;
    notifyListeners();

    CameraController? next;
    try {
      await _camera?.dispose();
      _camera = null;
      _cameraReady = false;

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', '设备上没有可用相机');
      }
      final back = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      // 优先申请录音权限以录制带声音的视频；如果用户拒绝麦克风，则自动退回
      // 无声相机，不能因为麦克风权限导致拍照也不可用。
      try {
        next = CameraController(
          back,
          ResolutionPreset.high,
          enableAudio: true,
        );
        await next.initialize();
      } on CameraException catch (error) {
        final audioDenied = error.code.toLowerCase().contains('audio');
        if (!audioDenied) rethrow;
        await next?.dispose();
        next = CameraController(
          back,
          ResolutionPreset.high,
          enableAudio: false,
        );
        await next.initialize();
      }
      if (_flashAuto) {
        try {
          await next.setFlashMode(FlashMode.auto);
        } catch (_) {
          // 有些设备/前置摄像头不支持闪光灯，保持可用即可。
        }
      }
      _camera = next;
      _cameraReady = true;
      _cameraError = null;
    } on CameraException catch (error) {
      await next?.dispose();
      _camera = null;
      _cameraReady = false;
      _cameraError = _cameraErrorMessage(error);
    } catch (error) {
      await next?.dispose();
      _camera = null;
      _cameraReady = false;
      _cameraError = '相机初始化失败，请稍后重试';
    } finally {
      _cameraInitializing = false;
      notifyListeners();
    }
  }

  String _cameraErrorMessage(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
        return '未获得相机权限，请允许后重试';
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
        return '相机权限被系统限制，请到系统设置中开启';
      case 'noCamera':
        return '设备上没有可用相机';
      default:
        return '相机不可用：${error.description ?? error.code}';
    }
  }

  Future<void> setFlashAuto(bool value) async {
    if (_flashAuto == value) return;
    _flashAuto = value;
    notifyListeners();
    final camera = _camera;
    if (camera != null && camera.value.isInitialized) {
      try {
        await camera.setFlashMode(value ? FlashMode.auto : FlashMode.off);
      } catch (_) {
        // 设备不支持时保留开关状态，相机重新初始化后会再次尝试。
      }
    }
  }

  /// 每个拍摄页在打开时领取一个相机租约。旧页面在路由切换过程中延迟释放相机时，
  /// 如果新页面已经接管了相机，旧页面的释放会被忽略，避免“重新拍摄”后卡在重试相机。
  int claimCameraLease() => ++_cameraLease;

  Future<void> releaseCameraForLease(int lease) async {
    if (lease != _cameraLease) return;
    await releaseCamera();
  }

  Future<void> releaseCamera() async {
    final camera = _camera;
    _camera = null;
    _cameraReady = false;
    notifyListeners();
    if (camera != null) {
      await camera.dispose();
    }
  }

  Future<XFile> takePicture() async {
    final camera = _camera;
    if (camera == null || !_cameraReady || !camera.value.isInitialized) {
      throw StateError('相机未就绪');
    }
    if (camera.value.isTakingPicture) {
      throw StateError('正在拍照');
    }
    return camera.takePicture();
  }

  Future<String> persistCapture(XFile picture) async {
    final directory = await getApplicationDocumentsDirectory();
    final captureDir = Directory('${directory.path}/captures');
    if (!await captureDir.exists()) {
      await captureDir.create(recursive: true);
    }
    final destination =
        '${captureDir.path}/zerocam_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return File(picture.path).copy(destination).then((file) => file.path);
  }

  /// 把相机插件产生的临时录像复制到临时目录，保证合成期间路径稳定。
  Future<String> persistRawVideo(XFile video) async {
    final directory = await getTemporaryDirectory();
    final videoDir = Directory('${directory.path}/zerocam_videos');
    if (!await videoDir.exists()) {
      await videoDir.create(recursive: true);
    }
    final destination =
        '${videoDir.path}/zerocam_raw_${DateTime.now().millisecondsSinceEpoch}.mp4';
    return File(video.path).copy(destination).then((file) => file.path);
  }

  // ---------- 定位 ----------

  LocationSettings get _locationSettings => LocationSettings(
        accuracy: _highAccuracy ? LocationAccuracy.best : LocationAccuracy.medium,
        distanceFilter: 0,
      );

  Future<void> initializeLocation() async {
    if (_locationSettingUp) return;
    _locationSettingUp = true;
    _locationLoading = true;
    _locationError = null;
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _locationError = '系统定位服务未开启';
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _locationError = '定位权限已被拒绝，请到系统设置中开启';
        return;
      }
      if (permission == LocationPermission.denied) {
        _locationError = '未获得定位权限，无法记录真实地点';
        return;
      }

      await _restartLocationUpdates();
      unawaited(_refreshCurrentPosition());
    } catch (_) {
      if (!_locationReady) {
        _locationError = '定位不可用，请检查权限和系统定位开关';
      }
    } finally {
      _locationLoading = false;
      _locationSettingUp = false;
      notifyListeners();
    }
  }

  Future<void> _restartLocationUpdates() async {
    await _positionSub?.cancel();
    _positionSub = null;
    if (!_realtime) {
      _updateHz = null;
      notifyListeners();
      return;
    }
    _positionSub = Geolocator.getPositionStream(locationSettings: _locationSettings)
        .listen(
      _applyPosition,
      onError: (_) {
        if (!_locationReady) {
          _locationError = '定位不可用，请检查权限和系统定位开关';
          notifyListeners();
        }
      },
      cancelOnError: false,
    );
  }

  Future<void> _refreshCurrentPosition() async {
    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: _locationSettings,
      ).timeout(const Duration(seconds: 15));
      _applyPosition(current);
    } catch (_) {
      if (!_locationReady) {
        notifyListeners();
      }
    }
  }

  void _applyPosition(Position position) {
    final now = DateTime.now().toUtc();
    _position = position;
    _receivedAt = now;
    _locationReady = true;
    _locationError = null;
    _timeOffsetSeconds =
        now.difference(position.timestamp.toUtc()).inMilliseconds / 1000;

    final previous = _lastPositionReceivedAt;
    if (previous != null) {
      final seconds = now.difference(previous).inMilliseconds / 1000;
      if (seconds >= 0.1) {
        _updateHz = (1 / seconds).clamp(0.1, 5.0);
      }
    }
    _lastPositionReceivedAt = now;
    notifyListeners();

    _maybeStartGeocoding(position);
  }

  Future<void> setHighAccuracy(bool value) async {
    if (_highAccuracy == value) return;
    _highAccuracy = value;
    notifyListeners();
    if (_locationSettingUp) return;
    try {
      // 即使还没有拿到第一点，也要按新的精度模式重启定位请求，
      // 这样启动页的“快速定位”才能真正缩短等待时间。
      await _restartLocationUpdates();
      unawaited(_refreshCurrentPosition());
    } catch (_) {
      // 保持上一次可用结果，下一次定位时重试。
    }
  }

  Future<void> setRealtime(bool value) async {
    if (_realtime == value) return;
    _realtime = value;
    notifyListeners();
    if (!value) {
      await _positionSub?.cancel();
      _positionSub = null;
      _updateHz = null;
      notifyListeners();
      return;
    }
    try {
      await _restartLocationUpdates();
      unawaited(_refreshCurrentPosition());
    } catch (_) {
      // 保持上一次可用结果，下一次定位时重试。
    }
  }

  Future<void> recalibrateTime() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: _locationSettings,
    ).timeout(const Duration(seconds: 12));
    _applyPosition(position);
  }

  // ---------- 地址解析（系统 Geocoder，免费、无 API Key） ----------

  void _maybeStartGeocoding(Position position) {
    if (_geocodingInFlight) return;
    final now = DateTime.now();
    final lastLat = _lastGeocodeLatitude;
    final lastLng = _lastGeocodeLongitude;
    if (lastLat != null && lastLng != null && _lastGeocodeAt != null) {
      final distance = _distanceMeters(
        lastLat,
        lastLng,
        position.latitude,
        position.longitude,
      );
      final elapsed = now.difference(_lastGeocodeAt!);
      if (distance < 30 && elapsed.inSeconds < 20) return;
    }
    unawaited(_resolveAddress(position.latitude, position.longitude));
  }

  Future<void> _resolveAddress(double latitude, double longitude) async {
    _geocodingInFlight = true;
    _addressLoading = true;
    _addressError = null;
    notifyListeners();

    try {
      // geocoding 5.1.x 的 Android 实现把 Locale.toString() 交给
      // Locale.forLanguageTag。Locale('zh', 'CN').toString() 是 "zh_CN"，
      // 下划线不是合法的 BCP 47 标签，系统会退回到设备语言（常见为英文）。
      // 这里让 languageCode 直接携带 "zh-CN"，使 toString() 输出合法标签；
      // iOS 的 Locale(identifier:) 也能识别该形式。
      const chineseLocale = Locale('zh-CN');
      final geocoding = Geocoding(locale: chineseLocale);
      final placemarks = await geocoding
          .placemarkFromCoordinates(
            latitude,
            longitude,
            locale: chineseLocale,
          )
          .timeout(const Duration(seconds: 8));
      String address = '';
      String fallback = '';
      for (final placemark in placemarks) {
        final candidate = formatPlacemarkAddress(placemark);
        if (candidate.isEmpty) continue;
        if (fallback.isEmpty) fallback = candidate;
        if (containsChinese(candidate)) {
          address = candidate;
          break;
        }
      }
      if (address.isEmpty) address = fallback;
      if (address.isNotEmpty) {
        _baseAddress = address;
        _baseAddressLatitude = latitude;
        _baseAddressLongitude = longitude;
        _addressError = null;
      } else {
        _addressError = '未找到对应地址';
      }
    } catch (_) {
      _addressError = '地址解析失败，可手动补充';
    } finally {
      _geocodingInFlight = false;
      _addressLoading = false;
      _lastGeocodeAt = DateTime.now();
      _lastGeocodeLatitude = latitude;
      _lastGeocodeLongitude = longitude;
      notifyListeners();
    }
  }

  double _distanceMeters(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = (latitude2 - latitude1) * math.pi / 180;
    final dLng = (longitude2 - longitude1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(latitude1 * math.pi / 180) *
            math.cos(latitude2 * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  Future<void> setAddressExtra(String value) async {
    final cleaned = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    addressExtra = cleaned;
    await _storage.saveAddressExtra(cleaned);
    notifyListeners();
  }

  // ---------- 模板 ----------

  TemplateContent contentFor(String templateId) {
    return _templateContent[templateId] ??
        TemplateContent.fromDefinition(templateById(templateId));
  }

  Future<void> applyTemplate({
    required String templateId,
    required String name,
    required Map<FieldKey, bool> fields,
    TemplateContent? content,
  }) async {
    final definition = templateById(templateId);
    final switchingTemplate = active.templateId != templateId;
    active = ActiveTemplate(
      templateId: templateId,
      name: name.trim().isEmpty ? definition.name : name.trim(),
      fields: Map<FieldKey, bool>.from(fields),
    );
    if (content != null) {
      _templateContent[templateId] = content;
      await _storage.saveTemplateContents(_templateContent);
    }
    if (switchingTemplate) {
      shotOverrides = ShotOverrides();
    }
    await _storage.saveActive(active);
    notifyListeners();
  }

  Future<void> setAdvancedEnabled(bool value) async {
    if (advancedEnabled == value) return;
    advancedEnabled = value;
    if (!value) {
      shotOverrides = ShotOverrides();
    }
    await _storage.saveAdvancedEnabled(value);
    notifyListeners();
  }

  void clearShotOverrides() {
    if (shotOverrides.isEmpty) return;
    shotOverrides = ShotOverrides();
    notifyListeners();
  }

  void updateShotOverrides(void Function(ShotOverrides overrides) change) {
    if (!advancedEnabled) return;
    change(shotOverrides);
    notifyListeners();
  }

  Future<void> updateActiveFields(Map<FieldKey, bool> fields) async {
    active = active.copyWith(fields: Map<FieldKey, bool>.from(fields));
    await _storage.saveActive(active);
    notifyListeners();
  }

  /// 正常拍摄的水印设置里直接修改备注时使用；属于模板内容，会持久化。
  Future<void> updateActiveContent({
    String? project,
    String? remark,
    String? weather,
  }) async {
    final current = contentFor(active.templateId);
    _templateContent[active.templateId] = TemplateContent(
      project: project ?? current.project,
      remark: remark ?? current.remark,
      weather: weather ?? current.weather,
    );
    notifyListeners();
    await _storage.saveTemplateContents(_templateContent);
  }

  WatermarkData buildWatermarkData({
    String? templateId,
    String? name,
    Map<FieldKey, bool>? fields,
    TemplateContent? content,
    DateTime? time,
    String? address,
    bool applyOverrides = false,
  }) {
    final id = templateId ?? active.templateId;
    final definition = templateById(id);
    final isActive = id == active.templateId;
    final overrides =
        applyOverrides && advancedEnabled ? shotOverrides : null;
    final resolvedName = overrides?.templateName ??
        name ??
        (isActive ? active.name : definition.name);
    final resolvedFields = fields ??
        (isActive ? active.fields : Map<FieldKey, bool>.from(definition.defaultFields));
    final resolvedContent = content ??
        _templateContent[id] ??
        TemplateContent.fromDefinition(definition);
    return WatermarkData(
      templateId: id,
      templateName: resolvedName,
      fields: Map<FieldKey, bool>.from(resolvedFields),
      project: overrides?.project ?? resolvedContent.project,
      remark: overrides?.remark ?? resolvedContent.remark,
      weather: overrides?.weather ?? resolvedContent.weather,
      time: overrides?.time ?? time ?? DateTime.now(),
      address: overrides?.address ?? address ?? displayAddress,
      latitude: overrides?.latitude ?? latitude,
      longitude: overrides?.longitude ?? longitude,
      accuracy: overrides?.accuracy ?? accuracy,
      altitude: overrides?.altitude ?? altitude,
    );
  }

  CaptureSnapshot buildCaptureSnapshot({
    required String imagePath,
    DateTime? time,
  }) {
    return CaptureSnapshot(
      watermark: buildWatermarkData(
        time: time ?? DateTime.now(),
        applyOverrides: true,
      ),
      timeOffsetSeconds: _timeOffsetSeconds,
      imagePath: imagePath,
      positionTimestamp: _position?.timestamp,
    );
  }

  Future<void> setLastCapture(CaptureSnapshot snapshot) async {
    lastCapture = snapshot;
    await _storage.saveLastCapture(snapshot);
    notifyListeners();
  }

  Future<void> recheckEnvironment() async {
    await initializeCamera();
    await initializeLocation();
    final position = _position;
    if (position != null && !addressReady) {
      unawaited(_resolveAddress(position.latitude, position.longitude));
    }
  }

  Future<void> openSystemSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // 相机资源不能在后台占用；回到前台后如果之前是就绪状态，则自动重新初始化。
      if (_camera != null || _cameraReady) {
        _cameraReadyBeforePause = _cameraReady;
        unawaited(releaseCamera());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraReadyBeforePause && !_cameraReady && !_cameraInitializing) {
        _cameraReadyBeforePause = false;
        unawaited(initializeCamera());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _camera?.dispose();
    super.dispose();
  }
}
