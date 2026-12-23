import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/app_template.dart';
import '../models/location_fix.dart';
import '../models/shot_overrides.dart';
import '../models/watermark_data.dart';
import '../utils/address_formatter.dart';
import '../utils/formatters.dart';
import 'haptic_service.dart';
import 'media_watermark_service.dart';
import 'sntp_client.dart';
import 'storage_service.dart';

/// 应用级状态：相机、定位、地址解析、模板与拍照快照。
class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController(StorageService storage)
    : _storage = storage,
      active = storage.loadActive(),
      addressExtra = storage.loadAddressExtra(),
      lastCapture = storage.loadLastCapture(),
      advancedEnabled = storage.loadAdvancedEnabled(),
      hapticEnabled = storage.loadHapticEnabled(),
      _templateContent = storage.loadTemplateContents() {
    HapticService.enabled = hapticEnabled;
    WidgetsBinding.instance.addObserver(this);
  }

  final StorageService _storage;
  final Map<String, TemplateContent> _templateContent;

  ActiveTemplate active;
  String addressExtra;
  CaptureSnapshot? lastCapture;
  bool advancedEnabled;
  bool hapticEnabled;
  ShotOverrides shotOverrides = ShotOverrides();

  static const MethodChannel _locationMethod = MethodChannel(
    'com.zerocam/location',
  );
  static const EventChannel _locationEvents = EventChannel(
    'com.zerocam/location_events',
  );
  static const Duration _cacheMaxAge = Duration(seconds: 60);
  static const double _cacheMaxAccuracyMeters = 50;
  static const int _liveMaxAgeMs = 10000;

  LocationFix? _position;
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
  StreamSubscription<Position>? _fastPositionSub;
  StreamSubscription<dynamic>? _nativeLocationSub;
  bool _nativeSubscribed = false;
  bool _nativeEngineRunning = false;
  bool _locationWasActiveBeforePause = false;
  DateTime? _locationSessionStartedAt;
  bool _liveFixReceived = false;
  bool _timeCalibrationInvalid = false;
  bool _sntpCalibrated = false;
  String? _sntpServer;
  Future<bool>? _sntpFuture;
  String? _currentProvider;
  bool _currentLocationCached = false;
  int? _firstLiveFixLatencyMs;
  int? _firstUsableLatencyMs;
  int? _cacheAgeSeconds;
  bool _cacheAccepted = false;
  String _cacheDecision = '未检查';
  int? _satellitesTotal;
  int? _satellitesUsed;
  DateTime? _lastLiveAppliedAt;
  final List<String> _locationLogs = [];
  final Map<String, String> _providerStatus = {};
  String _lastProviderError = '';

  String _locationPermissionStatus = '未知';
  String _cameraPermissionStatus = '未知';
  String _microphonePermissionStatus = '未知';
  Map<dynamic, dynamic> _locationCapabilities = {};

  String _baseAddress = '';
  double? _baseAddressLatitude;
  double? _baseAddressLongitude;
  bool _addressLoading = false;
  String? _addressError;
  bool _geocodingInFlight = false;
  DateTime? _lastGeocodeAt;
  double? _lastGeocodeLatitude;
  double? _lastGeocodeLongitude;
  int? _addressElapsedMs;
  String? _addressSource;
  String? _addressFallbackError;
  DateTime? _lastFallbackRequestAt;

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
  double? get altitude => _position?.altitude;

  DateTime? get positionTimestamp => _position?.timestamp;
  DateTime? get receivedAt => _receivedAt;
  double? get timeOffsetSeconds => _timeOffsetSeconds;
  double? get updateHz => _updateHz;

  /// 时间校准优先使用免费 NTP；NTP 失败时才使用实时定位时间戳。
  /// 启动缓存只先显示坐标，不参与对时。
  bool get timeCalibrated =>
      _timeOffsetSeconds != null && (_sntpCalibrated || _liveFixReceived);

  /// 已收到实时定位，但定位源时间戳不可靠（例如模拟器返回 1970 年）。
  bool get timeCalibrationInvalid => _timeCalibrationInvalid && !timeCalibrated;

  String get timeCalibrationStatus {
    if (timeCalibrated) {
      return _sntpCalibrated ? '已校准（NTP）' : '已校准（定位）';
    }
    if (timeCalibrationInvalid) return '时间戳无效';
    if (locationUsingCache) return '等待实时定位';
    return '等待校准';
  }

  String get timeSourceLabel {
    if (_sntpCalibrated) return '网络时间（${_sntpServer ?? 'NTP'}）';
    if (_timeOffsetSeconds != null && _liveFixReceived) return '实时定位时间戳';
    return '等待校准';
  }

  /// 当前展示的位置是否来自启动缓存（尚未收到实时定位）。
  bool get locationUsingCache => _currentLocationCached;

  String get currentLocationProvider => _currentProvider ?? '—';
  int? get firstLiveFixLatencyMs => _firstLiveFixLatencyMs;
  int? get firstUsableLatencyMs => _firstUsableLatencyMs;
  int? get cacheAgeSeconds => _cacheAgeSeconds;
  bool get cacheAccepted => _cacheAccepted;
  String get cacheDecision => _cacheDecision;
  int? get satelliteCount => _satellitesTotal;
  int? get satellitesUsed => _satellitesUsed;
  String get locationPermissionStatus => _locationPermissionStatus;
  String get cameraPermissionStatus => _cameraPermissionStatus;
  String get microphonePermissionStatus => _microphonePermissionStatus;
  String get providerStatusSummary {
    if (_providerStatus.isEmpty) return '尚未启动';
    const order = ['gps', 'network', 'fused', 'gnss', 'system'];
    final entries = <String>[];
    for (final key in order) {
      if (_providerStatus.containsKey(key)) {
        entries.add('$key=${_providerStatus[key]}');
      }
    }
    return entries.isEmpty ? _providerStatus.toString() : entries.join(' · ');
  }

  Map<dynamic, dynamic> get locationCapabilities => _locationCapabilities;
  String get lastProviderError => _lastProviderError;
  List<String> get locationDiagnosticsLogs => List.unmodifiable(_locationLogs);
  String get locationDiagnosticsText {
    final buffer = StringBuffer()
      ..writeln('时间: ${DateTime.now().toIso8601String()}')
      ..writeln(
        '权限: 定位=$_locationPermissionStatus, 相机=$_cameraPermissionStatus, 麦克风=$_microphonePermissionStatus',
      )
      ..writeln('Provider 状态: $providerStatusSummary')
      ..writeln(
        '当前 Provider: $currentLocationProvider (${_currentLocationCached ? '缓存' : '实时'})',
      )
      ..writeln(
        '首次实时定位: ${_firstLiveFixLatencyMs == null ? '—' : '$_firstLiveFixLatencyMs ms'}',
      )
      ..writeln(
        '首次可用位置: ${_firstUsableLatencyMs == null ? '—' : '$_firstUsableLatencyMs ms'}',
      )
      ..writeln(
        '卫星数量: ${_satellitesTotal ?? '—'} (参与定位 ${_satellitesUsed ?? '—'})',
      )
      ..writeln(
        '当前精度: ${accuracy == null ? '—' : '${accuracy!.toStringAsFixed(1)} m'}',
      )
      ..writeln('缓存判定: $_cacheDecision (年龄 ${_cacheAgeSeconds ?? '—'} s)')
      ..writeln(
        '时间校准: ${timeCalibrated ? formatTimeOffset(_timeOffsetSeconds) : timeCalibrationStatus} ($timeSourceLabel)',
      )
      ..writeln(
        '地址来源: ${_addressSource ?? '—'} (${_addressElapsedMs ?? '—'} ms)',
      )
      ..writeln('备用地址错误: ${_addressFallbackError ?? '无'}')
      ..writeln(
        '能力: fine=${_locationCapabilities['fineGranted']}, coarse=${_locationCapabilities['coarseGranted']}, fused=${_locationCapabilities['fusedSource']}',
      )
      ..writeln(
        '最近错误: ${_lastProviderError.isEmpty ? '无' : _lastProviderError}',
      )
      ..writeln('--- 最近日志 ---');
    final recent = _locationLogs.length > 30
        ? _locationLogs.sublist(_locationLogs.length - 30)
        : _locationLogs;
    buffer.writeln(recent.join('\n'));
    return buffer.toString();
  }

  String get baseAddress => _baseAddress;
  bool get addressLoading => _addressLoading;
  String? get addressError => _addressError;
  int? get addressElapsedMs => _addressElapsedMs;
  String? get addressSource => _addressSource;
  String? get addressFallbackError => _addressFallbackError;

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
      _cameraReady &&
      _locationReady &&
      timeCalibrated &&
      addressReady &&
      !_addressLoading;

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
    // 时间校准使用免费公共 NTP，与权限请求/相机/定位并行，不等待卫星。
    unawaited(_calibrateTimeWithNtp());
    // 权限先统一请求一次，避免相机和定位两个插件同时弹系统权限框互相抢占。
    // 权限完成后，相机、定位两条初始化链并发执行；地址解析由定位首点异步触发。
    await _requestStartupPermissions();
    await Future.wait([initializeLocation(), initializeCamera()]);
    _initializing = false;
    _initialized = true;
    notifyListeners();
  }

  /// 1.3.0 起官方模板名称简化为“零点相机”。保留老的
  /// ⚪道经纬度 → 官方模板迁移逻辑；已主动选择其他模板的保持不变。
  Future<void> ensureOfficialDefaultTemplate() async {
    if (active.templateId == 'official' && active.name == '零点相机官方') {
      active = active.copyWith(name: '零点相机');
      await _storage.saveActive(active);
      notifyListeners();
    }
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
      // 权限由启动时的统一请求负责，这里只检查结果，避免相机插件在
      // 启动并发期间再次弹权限框。若用户拒绝，则直接给出明确错误。
      final cameraPermission = await Permission.camera.status;
      _cameraPermissionStatus = _permissionLabel(cameraPermission);
      if (!cameraPermission.isGranted) {
        _cameraError = cameraPermission.isPermanentlyDenied
            ? '相机权限被系统限制，请到系统设置中开启'
            : '未获得相机权限，请允许后重试';
        _cameraReady = false;
        return;
      }
      final microphonePermission = await Permission.microphone.status;
      _microphonePermissionStatus = _permissionLabel(microphonePermission);
      final enableAudio = microphonePermission.isGranted;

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
      // 麦克风权限被拒绝时直接使用无声相机；不能因为麦克风导致拍照不可用。
      try {
        next = CameraController(
          back,
          ResolutionPreset.high,
          enableAudio: enableAudio,
        );
        await next.initialize();
      } on CameraException catch (error) {
        final audioDenied = error.code.toLowerCase().contains('audio');
        if (!audioDenied || !enableAudio) rethrow;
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
    // 取景框和成片统一为 3:4；保留裁剪后的相机原始分辨率。
    final bytes = await File(picture.path).readAsBytes();
    final cropped = await cropImageForCamera(bytes);
    await File(destination).writeAsBytes(cropped, flush: true);
    return destination;
  }

  /// 把相机插件产生的临时录像复制到临时目录，保证合成期间路径稳定。
  Future<String> persistRawVideo(XFile video) async {
    final directory = await getTemporaryDirectory();
    final videoDir = Directory('${directory.path}/zerocam_videos');
    if (!await videoDir.exists()) {
      await videoDir.create(recursive: true);
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final sourceCopy = '${videoDir.path}/zerocam_raw_$stamp.mp4';
    final destination = '${videoDir.path}/zerocam_camera_$stamp.mp4';
    await File(video.path).copy(sourceCopy);
    try {
      // 相机取景框为 3:4；录像同样居中裁成 3:4，保证预览与成片一致。
      await cropVideoForWatermark(
        inputPath: sourceCopy,
        outputPath: destination,
      );
    } finally {
      try {
        final raw = File(sourceCopy);
        if (await raw.exists()) await raw.delete();
      } catch (_) {
        // 临时原始文件清理失败不影响成片。
      }
    }
    return destination;
  }

  // ---------- 定位 ----------

  // ---------- 定位：多源并行、缓存、渐进精度、诊断 ----------

  /// iOS/回退流：系统 CLLocationManager 高精度流。
  LocationSettings get _locationSettings => const LocationSettings(
    accuracy: LocationAccuracy.best,
    distanceFilter: 0,
  );

  /// iOS 的第二路快速流。Android 使用原生 GPS / NETWORK / FUSED 三路。
  LocationSettings get _fastLocationSettings => const LocationSettings(
    accuracy: LocationAccuracy.medium,
    distanceFilter: 0,
  );

  Future<void> initializeLocation() async {
    if (_locationSettingUp) return;
    _locationSettingUp = true;
    _locationLoading = true;
    _locationError = null;
    notifyListeners();

    try {
      final permission = await Permission.locationWhenInUse.status;
      _locationPermissionStatus = _permissionLabel(permission);
      if (!permission.isGranted) {
        _locationError = permission.isPermanentlyDenied
            ? '定位权限已被拒绝，请到系统设置中开启'
            : '未获得定位权限，无法记录真实地点';
        _recordLocationLog('定位权限未授权：${permission.name}');
        return;
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _locationError = '系统定位服务未开启';
        _recordLocationLog('系统定位服务未开启');
        return;
      }

      await _startLocationSources();
      await _loadLastKnownOnIos();
      _recordLocationLog('定位已启动，权限=${permission.name}，模式=$_highAccuracy');
    } catch (e) {
      if (!_locationReady) {
        _locationError = '定位不可用，请检查权限和系统定位开关';
      }
      _recordLocationLog('定位启动失败：$e');
    } finally {
      _locationLoading = false;
      _locationSettingUp = false;
      notifyListeners();
    }
  }

  Future<void> _startLocationSources() async {
    if (!_realtime) {
      _updateHz = null;
      notifyListeners();
      return;
    }
    _locationSessionStartedAt ??= DateTime.now();
    if (Platform.isAndroid) {
      await _startNativeLocationEngine();
    } else {
      await _startGeolocatorSources();
    }
  }

  Future<void> _startNativeLocationEngine() async {
    if (_nativeEngineRunning) return;
    if (!_nativeSubscribed) {
      _nativeLocationSub = _locationEvents.receiveBroadcastStream().listen(
        _onNativeLocationEvent,
        onError: (Object error, StackTrace stack) {
          _handleLocationStreamError('native', error);
        },
        cancelOnError: false,
      );
      _nativeSubscribed = true;
    }
    final result = await _locationMethod.invokeMethod<Map<dynamic, dynamic>>(
      'start',
    );
    if (result != null) {
      _locationCapabilities = Map<dynamic, dynamic>.from(result);
    }
    _nativeEngineRunning = true;
    _recordLocationLog(
      '原生多源引擎启动：fine=${_locationCapabilities['fineGranted']} '
      'coarse=${_locationCapabilities['coarseGranted']} '
      'fused=${_locationCapabilities['fusedSource']}',
    );
    notifyListeners();
  }

  Future<void> _startGeolocatorSources() async {
    await _positionSub?.cancel();
    _positionSub = null;
    await _fastPositionSub?.cancel();
    _fastPositionSub = null;
    _recordLocationLog('iOS/回退定位：启动高精度与快速两路 CLLocationManager');

    _positionSub =
        Geolocator.getPositionStream(
          locationSettings: _locationSettings,
        ).listen(
          (position) {
            _handleIncomingFix(
              LocationFix.fromGeolocator(
                latitude: position.latitude,
                longitude: position.longitude,
                accuracy: position.accuracy,
                altitude: position.hasAltitude ? position.altitude : null,
                speed: position.hasSpeed ? position.speed : null,
                bearing: position.heading,
                timestamp: position.timestamp,
                provider: 'gps',
              ),
            );
          },
          onError: (Object error) => _handleLocationStreamError('gps', error),
          cancelOnError: false,
        );

    _fastPositionSub =
        Geolocator.getPositionStream(
          locationSettings: _fastLocationSettings,
        ).listen(
          (position) {
            _handleIncomingFix(
              LocationFix.fromGeolocator(
                latitude: position.latitude,
                longitude: position.longitude,
                accuracy: position.accuracy,
                altitude: position.hasAltitude ? position.altitude : null,
                speed: position.hasSpeed ? position.speed : null,
                bearing: position.heading,
                timestamp: position.timestamp,
                provider: 'fused',
              ),
            );
          },
          onError: (Object error) => _handleLocationStreamError('fused', error),
          cancelOnError: false,
        );
  }

  Future<void> _loadLastKnownOnIos() async {
    if (Platform.isAndroid) return;
    try {
      final cached = await Geolocator.getLastKnownPosition();
      if (cached != null) {
        _handleIncomingFix(
          LocationFix.fromGeolocator(
            latitude: cached.latitude,
            longitude: cached.longitude,
            accuracy: cached.accuracy,
            altitude: cached.hasAltitude ? cached.altitude : null,
            speed: cached.hasSpeed ? cached.speed : null,
            bearing: cached.heading,
            timestamp: cached.timestamp,
            provider: 'cache',
            cached: true,
          ),
        );
      }
    } catch (_) {
      // 没有缓存或系统拒绝时忽略，不影响实时定位。
    }
  }

  Future<void> _stopLocationSources() async {
    await _positionSub?.cancel();
    _positionSub = null;
    await _fastPositionSub?.cancel();
    _fastPositionSub = null;
    if (Platform.isAndroid && _nativeEngineRunning) {
      try {
        await _locationMethod.invokeMethod<void>('stop');
      } catch (_) {
        // 原生通道已销毁（例如测试/引擎回收）时忽略。
      }
      _nativeEngineRunning = false;
    }
    _updateHz = null;
    notifyListeners();
  }

  void _handleIncomingFix(LocationFix fix) {
    if (!fix.isValidCoordinate) {
      _recordLocationLog(
        '丢弃无效坐标 provider=${fix.provider} lat=${fix.latitude} lng=${fix.longitude}',
      );
      return;
    }
    if (fix.cached || fix.ageMs > _liveMaxAgeMs) {
      _considerCachedFix(fix);
      return;
    }
    _applyLiveFix(fix);
  }

  void _considerCachedFix(LocationFix fix) {
    final ageSeconds = (fix.ageMs / 1000).ceil();
    _cacheAgeSeconds = ageSeconds;
    final accuracy = fix.accuracy;
    final validAge = fix.ageMs <= _cacheMaxAge.inMilliseconds;
    final validAccuracy =
        accuracy != null && accuracy > 0 && accuracy <= _cacheMaxAccuracyMeters;

    if (_liveFixReceived) {
      _cacheDecision = '已有实时定位，缓存忽略';
      return;
    }
    if (!validAge || !validAccuracy) {
      _cacheDecision = !validAge
          ? '缓存过期（${ageSeconds}s）'
          : '缓存精度不足（${accuracy?.toStringAsFixed(1) ?? '未知'}m）';
      _recordLocationLog(
        '缓存被拒绝 provider=${fix.provider} age=${ageSeconds}s '
        'acc=${accuracy?.toStringAsFixed(1) ?? '未知'}m',
      );
      return;
    }
    final currentAccuracy = _position?.accuracy;
    if (currentAccuracy != null && accuracy >= currentAccuracy - 0.01) {
      _cacheDecision = '已有更优缓存，忽略';
      return;
    }

    _cacheAccepted = true;
    _cacheDecision = '有效缓存（${ageSeconds}s，±${accuracy.toStringAsFixed(1)}m）';
    _currentLocationCached = true;
    _currentProvider = fix.provider;
    _firstUsableLatencyMs ??= _latencyMs();
    final cachedFix = fix.copyWith(cached: true);
    _position = cachedFix;
    _receivedAt = DateTime.now().toUtc();
    _locationReady = true;
    _locationError = null;
    _recordLocationLog(
      '采用缓存 provider=${fix.provider} age=${ageSeconds}s '
      'acc=${accuracy.toStringAsFixed(1)}m（不是实时定位，不用于对时）',
    );
    notifyListeners();
  }

  void _applyLiveFix(LocationFix fix) {
    if (_liveFixReceived && !_shouldReplaceWithLive(fix)) {
      return;
    }
    final firstLive = !_liveFixReceived;
    final now = DateTime.now().toUtc();
    _position = fix;
    _receivedAt = now;
    _liveFixReceived = true;
    _locationReady = true;
    _locationError = null;
    _currentLocationCached = false;
    _currentProvider = fix.provider;
    _lastLiveAppliedAt = now;
    _firstUsableLatencyMs ??= _latencyMs();
    _firstLiveFixLatencyMs ??= _latencyMs();
    _cacheDecision = '已切换实时定位';

    // Position 的 timestamp 是定位源生成时间，ageMs 是单调时钟计算的年龄。
    // 用“接收时间 - 定位时间 - 年龄”估算手机时钟偏差，避免把网络定位延迟算成时间误差。
    if (fix.hasReliableTimestamp) {
      if (!_sntpCalibrated) {
        final clockOffset =
            now.difference(fix.timestamp.toUtc()) -
            Duration(milliseconds: fix.ageMs);
        _timeOffsetSeconds = clockOffset.inMilliseconds / 1000.0;
      }
      _timeCalibrationInvalid = false;
    } else {
      // 模拟器/测试 Provider 常返回 1970 时间戳；绝不把这种值写进时间偏差。
      if (!_sntpCalibrated) {
        _timeCalibrationInvalid = true;
        _recordLocationLog(
          '定位时间戳不可靠，跳过时间校准：${fix.timestamp.toIso8601String()}',
        );
      } else {
        _recordLocationLog('定位时间戳不可靠，但已有 NTP 对时，忽略');
      }
    }

    final previous = _lastPositionReceivedAt;
    if (previous != null) {
      final seconds = now.difference(previous).inMilliseconds / 1000;
      if (seconds >= 0.1) {
        _updateHz = (1 / seconds).clamp(0.1, 5.0);
      }
    }
    _lastPositionReceivedAt = now;
    _recordLocationLog(
      '${firstLive ? '首次实时定位' : '精度更新'} provider=${fix.provider} '
      'lat=${fix.latitude.toStringAsFixed(6)} lng=${fix.longitude.toStringAsFixed(6)} '
      'acc=${fix.accuracy?.toStringAsFixed(1) ?? '未知'}m age=${fix.ageMs}ms '
      'first=${_firstLiveFixLatencyMs ?? '—'}ms '
      'sats=${_satellitesUsed ?? '—'}/${_satellitesTotal ?? '—'}',
    );
    notifyListeners();
    _maybeStartGeocoding(fix);
  }

  bool _shouldReplaceWithLive(LocationFix candidate) {
    final current = _position;
    if (current == null) return true;
    final newAccuracy = candidate.accuracy;
    final currentAccuracy = current.accuracy;
    if (newAccuracy == null) return false;
    if (currentAccuracy == null) return true;
    if (newAccuracy < currentAccuracy - 0.5) return true;
    final sinceApplied = _lastLiveAppliedAt == null
        ? const Duration(hours: 1)
        : DateTime.now().difference(_lastLiveAppliedAt!);
    // 同一 Provider 的连续结果允许精度轻微波动，保持 GPS/北斗连续刷新；
    // 不同 Provider 只有在结果明显更优或当前结果较旧时才替换，避免网络粗定位盖掉卫星结果。
    if (sinceApplied.inSeconds >= 1 &&
        candidate.provider == current.provider &&
        newAccuracy <= currentAccuracy * 1.25) {
      return true;
    }
    return sinceApplied.inSeconds >= 10 &&
        newAccuracy <= currentAccuracy * 1.25;
  }

  int? _latencyMs() {
    final start = _locationSessionStartedAt;
    if (start == null) return null;
    return DateTime.now().difference(start).inMilliseconds;
  }

  void _onNativeLocationEvent(dynamic event) {
    if (event is! Map) return;
    final raw = Map<dynamic, dynamic>.from(event);
    switch (raw['type']) {
      case 'fix':
        try {
          _handleIncomingFix(LocationFix.fromNative(raw));
        } catch (e) {
          _recordLocationLog('解析定位事件失败：$e');
        }
        break;
      case 'satellites':
        final total = (raw['total'] as num?)?.toInt();
        final used = (raw['used'] as num?)?.toInt();
        if (total != _satellitesTotal || used != _satellitesUsed) {
          _satellitesTotal = total;
          _satellitesUsed = used;
          _recordLocationLog('卫星数量 total=${total ?? '—'} used=${used ?? '—'}');
          notifyListeners();
        }
        break;
      case 'status':
        final provider = (raw['provider'] as String?) ?? 'unknown';
        final status = (raw['status'] as String?) ?? 'unknown';
        final message = raw['message'] as String?;
        _providerStatus[provider] = status;
        if (status == 'error' ||
            status == 'permission' ||
            status == 'unavailable') {
          _lastProviderError =
              '$provider=$status${message == null ? '' : ' ($message)'}';
        }
        _recordLocationLog(
          '源状态 $provider=$status${message == null ? '' : ' $message'}',
        );
        notifyListeners();
        break;
    }
  }

  void _handleLocationStreamError(String provider, Object error) {
    _recordLocationLog('定位流错误 $provider：$error');
    if (!_locationReady && _locationError == null) {
      _locationError = '定位不可用，请检查权限和系统定位开关';
    }
    notifyListeners();
  }

  void _recordLocationLog(String message) {
    final now = DateTime.now();
    final stamp =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}.'
        '${now.millisecond.toString().padLeft(3, '0')}';
    final line = '$stamp $message';
    _locationLogs.add(line);
    if (_locationLogs.length > 80) {
      _locationLogs.removeAt(0);
    }
    debugPrint('【定位诊断】$line');
  }

  String _permissionLabel(PermissionStatus status) {
    if (status.isGranted) return '已授权';
    if (status.isLimited) return '有限授权';
    if (status.isPermanentlyDenied) return '永久拒绝';
    if (status.isRestricted) return '受限';
    if (status.isDenied) return '未授权';
    return status.name;
  }

  Future<void> _requestStartupPermissions() async {
    final statuses = await [
      Permission.locationWhenInUse,
      Permission.camera,
      Permission.microphone,
    ].request();
    final location =
        statuses[Permission.locationWhenInUse] ?? PermissionStatus.denied;
    final camera = statuses[Permission.camera] ?? PermissionStatus.denied;
    final microphone =
        statuses[Permission.microphone] ?? PermissionStatus.denied;
    _locationPermissionStatus = _permissionLabel(location);
    _cameraPermissionStatus = _permissionLabel(camera);
    _microphonePermissionStatus = _permissionLabel(microphone);
    _recordLocationLog(
      '权限请求：定位=${location.name} 相机=${camera.name} 麦克风=${microphone.name}',
    );
    notifyListeners();
  }

  Future<void> setHighAccuracy(bool value) async {
    // 多源引擎始终同时运行 GPS/网络/融合，不再通过关闭 GPS 来“换速度”。
    // 保留该方法避免旧入口编译失败，但不会停止任何定位源。
    _highAccuracy = value;
    notifyListeners();
    _recordLocationLog('精度模式标记=$value（多源保持运行）');
  }

  Future<void> setRealtime(bool value) async {
    if (_realtime == value) return;
    _realtime = value;
    notifyListeners();
    if (!value) {
      await _stopLocationSources();
      _updateHz = null;
      notifyListeners();
      return;
    }
    try {
      await initializeLocation();
    } catch (_) {
      // 保持上一次可用结果，下一次定位时重试。
    }
  }

  Future<bool> _calibrateTimeWithNtp() {
    final inFlight = _sntpFuture;
    if (inFlight != null) return inFlight;
    final future = _runNtpCalibration();
    _sntpFuture = future;
    unawaited(
      future.then((_) {
        if (identical(_sntpFuture, future)) _sntpFuture = null;
      }),
    );
    return future;
  }

  Future<bool> _runNtpCalibration() async {
    _recordLocationLog('NTP 对时开始（免费公共服务器）');
    try {
      final result = await SntpClient.query();
      if (result == null) {
        _recordLocationLog('NTP 对时失败，继续等待实时定位时间戳');
        return false;
      }
      _sntpCalibrated = true;
      _sntpServer = result.server;
      _timeOffsetSeconds = result.deviceAhead.inMilliseconds / 1000.0;
      _timeCalibrationInvalid = false;
      _recordLocationLog(
        'NTP 对时完成 server=${result.server} 设备快=${result.deviceAhead.inMilliseconds}ms',
      );
      notifyListeners();
      return true;
    } catch (e) {
      _recordLocationLog('NTP 对时异常：$e');
      return false;
    }
  }

  Future<void> recalibrateTime() async {
    if (await _calibrateTimeWithNtp()) {
      return;
    }
    if (_sntpCalibrated) {
      throw StateError('NTP 暂不可用，保留上次对时结果');
    }
    final fix = _position;
    if (fix == null || !_liveFixReceived) {
      throw StateError('等待实时定位后再校准时间');
    }
    if (!fix.hasReliableTimestamp) {
      _timeCalibrationInvalid = true;
      notifyListeners();
      throw StateError('定位时间戳不可靠，无法校准时间');
    }
    final now = DateTime.now().toUtc();
    final clockOffset =
        now.difference(fix.timestamp.toUtc()) -
        Duration(milliseconds: fix.ageMs);
    _timeOffsetSeconds = clockOffset.inMilliseconds / 1000.0;
    _recordLocationLog(
      '手动时间校准 provider=${fix.provider} offset=${_timeOffsetSeconds!.toStringAsFixed(3)}s',
    );
    notifyListeners();
  }

  // ---------- 地址解析（系统 Geocoder 优先，OSM Photon 免费备用） ----------

  void _maybeStartGeocoding(LocationFix position) {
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
      if (distance < 30) {
        // 地址已经成功后，原地刷新无需反复请求；失败时才每 30 秒重试一次。
        if (addressReady) return;
        if (elapsed.inSeconds < 30) return;
      }
    }
    unawaited(_resolveAddress(position.latitude, position.longitude));
  }

  Future<void> _resolveAddress(double latitude, double longitude) async {
    _geocodingInFlight = true;
    _addressLoading = true;
    _addressError = null;
    _addressSource = null;
    _addressElapsedMs = null;
    _addressFallbackError = null;
    notifyListeners();
    final total = Stopwatch()..start();

    var primaryAddress = '';
    var primaryElapsedMs = 0;
    var primaryError = '';
    try {
      primaryElapsedMs = 0;
      // geocoding 5.1.x 的 Android 实现把 Locale.toString() 交给
      // Locale.forLanguageTag。Locale('zh', 'CN').toString() 是 "zh_CN"，
      // 下划线不是合法的 BCP 47 标签，系统会退回到设备语言（常见为英文）。
      // 这里让 languageCode 直接携带 "zh-CN"，使 toString() 输出合法标签；
      // iOS 的 Locale(identifier:) 也能识别该形式。
      const chineseLocale = Locale('zh-CN');
      final geocoding = Geocoding(locale: chineseLocale);
      final stopwatch = Stopwatch()..start();
      final placemarks = await geocoding
          .placemarkFromCoordinates(latitude, longitude, locale: chineseLocale)
          .timeout(const Duration(seconds: 3));
      primaryElapsedMs = stopwatch.elapsedMilliseconds;
      var fallback = '';
      for (final placemark in placemarks) {
        final candidate = formatPlacemarkAddress(placemark);
        if (candidate.isEmpty) continue;
        if (fallback.isEmpty) fallback = candidate;
        if (containsChinese(candidate)) {
          primaryAddress = candidate;
          break;
        }
      }
      if (primaryAddress.isEmpty) primaryAddress = fallback;
    } catch (e) {
      primaryElapsedMs = total.elapsedMilliseconds;
      primaryError = '$e';
    }
    _recordLocationLog(
      '地址主解析 系统Geocoder 耗时=${primaryElapsedMs}ms '
      '结果=${primaryAddress.isEmpty ? '空' : (containsChinese(primaryAddress) ? '中文' : '非中文')}'
      '${primaryError.isEmpty ? '' : ' 错误=$primaryError'}',
    );

    var address = primaryAddress;
    String? source = primaryAddress.isNotEmpty ? '系统 Geocoder' : null;

    // 系统 Geocoder 失败、超时，或只返回非中文地址时，尝试免费 OSM Photon 备用服务。
    if (address.isEmpty || !containsChinese(address)) {
      try {
        final fallback = await _photonReverse(
          latitude,
          longitude,
        ).timeout(const Duration(seconds: 5));
        if (fallback.isNotEmpty) {
          if (address.isEmpty || containsChinese(fallback)) {
            address = fallback;
            source = 'OSM Photon';
          }
        } else {
          _addressFallbackError = 'OSM 无结果';
        }
      } catch (e) {
        _addressFallbackError = '$e';
      }
      _recordLocationLog(
        '地址备用解析 结果=${_addressFallbackError ?? (address.isEmpty ? '空' : '有')} '
        '总耗时=${total.elapsedMilliseconds}ms',
      );
    }

    _addressElapsedMs = total.elapsedMilliseconds;
    if (address.isNotEmpty) {
      _baseAddress = address;
      _baseAddressLatitude = latitude;
      _baseAddressLongitude = longitude;
      _addressError = null;
      _addressSource = source;
    } else {
      _addressFallbackError = _addressFallbackError ?? primaryError;
      _addressError = '地址解析失败，可手动补充';
      _addressSource = null;
    }

    _geocodingInFlight = false;
    _addressLoading = false;
    _lastGeocodeAt = DateTime.now();
    _lastGeocodeLatitude = latitude;
    _lastGeocodeLongitude = longitude;
    notifyListeners();
  }

  Future<String> _photonReverse(double latitude, double longitude) async {
    final last = _lastFallbackRequestAt;
    if (last != null) {
      final wait =
          const Duration(milliseconds: 1100) - DateTime.now().difference(last);
      if (!wait.isNegative) {
        await Future<void>.delayed(wait);
      }
    }
    _lastFallbackRequestAt = DateTime.now();

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final uri = Uri.https('photon.komoot.io', '/reverse', {
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'limit': '1',
      });
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 3));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'ZerocamFreeCamera/1.3.1 (https://github.com/input111/Zerocam)',
      );
      request.headers.set(HttpHeaders.acceptLanguageHeader, 'zh-CN,zh;q=0.9');
      final response = await request.close().timeout(
        const Duration(seconds: 4),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map) return '';
      final features = decoded['features'];
      if (features is List && features.isNotEmpty) {
        final first = features.first;
        if (first is Map) {
          final properties = first['properties'];
          if (properties is Map) {
            final formatted = formatPhotonAddress(
              Map<String, dynamic>.from(properties),
            );
            if (formatted.isNotEmpty) return formatted;
          }
        }
      }
      return '';
    } finally {
      client.close(force: true);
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
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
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

  Future<void> setHapticEnabled(bool value) async {
    if (hapticEnabled == value) return;
    hapticEnabled = value;
    HapticService.enabled = value;
    await _storage.saveHapticEnabled(value);
    notifyListeners();
    if (value) {
      // 开启时演示一次触感，让用户在“我的”页面确认效果。
      HapticService.tap();
    }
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
    final overrides = applyOverrides && advancedEnabled ? shotOverrides : null;
    final resolvedName =
        overrides?.templateName ??
        name ??
        (isActive ? active.name : definition.name);
    final resolvedFields =
        fields ??
        (isActive
            ? active.fields
            : Map<FieldKey, bool>.from(definition.defaultFields));
    final resolvedContent =
        content ??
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
    await _requestStartupPermissions();
    await Future.wait([initializeCamera(), initializeLocation()]);
    final position = _position;
    // 缓存只用于先显示坐标，不拿缓存虚假地对时或解析地址；收到实时定位后再解析。
    if (position != null &&
        _liveFixReceived &&
        !addressReady &&
        !_geocodingInFlight) {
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
      // 后台不保留任何定位监听，避免 GPS/网络 Provider 持续耗电。
      final hadActiveLocation =
          _realtime &&
          (_nativeEngineRunning ||
              _positionSub != null ||
              _fastPositionSub != null);
      if (hadActiveLocation && !_locationWasActiveBeforePause) {
        _locationWasActiveBeforePause = true;
        _recordLocationLog('进入后台，停止定位源');
        unawaited(_stopLocationSources());
      }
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
      if (_locationWasActiveBeforePause && _realtime) {
        _locationWasActiveBeforePause = false;
        _recordLocationLog('回到前台，重新启动定位源');
        unawaited(initializeLocation());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _fastPositionSub?.cancel();
    _nativeLocationSub?.cancel();
    if (Platform.isAndroid && _nativeEngineRunning) {
      unawaited(_locationMethod.invokeMethod<void>('stop'));
    }
    _camera?.dispose();
    super.dispose();
  }
}
