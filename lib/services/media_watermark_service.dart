import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// 图片/视频水印添加共用的固定输出规格。
const int kWatermarkImageWidth = 1080;
const int kWatermarkImageHeight = 1440;
const int kWatermarkVideoWidth = 720;
const int kWatermarkVideoHeight = 960;

/// 将任意比例图片居中裁剪为固定 3:4，并缩放到 1080×1440。
///
/// 使用 compute 放到后台 isolate，避免大图解码阻塞界面。
Future<Uint8List> cropImageForWatermark(Uint8List bytes) {
  return compute(_cropImageIsolate, {
    'bytes': bytes,
    'width': kWatermarkImageWidth,
    'height': kWatermarkImageHeight,
  });
}

Uint8List _cropImageIsolate(Map<String, Object> args) {
  return cropImageBytes(
    args['bytes'] as Uint8List,
    width: args['width'] as int,
    height: args['height'] as int,
  );
}

/// 纯函数版本，便于单元测试。
Uint8List cropImageBytes(
  Uint8List bytes, {
  int width = kWatermarkImageWidth,
  int height = kWatermarkImageHeight,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('无法读取这张图片');
  }
  final oriented = img.bakeOrientation(decoded);
  final targetAspect = width / height;
  final sourceAspect = oriented.width / oriented.height;

  late int cropWidth;
  late int cropHeight;
  if (sourceAspect > targetAspect) {
    cropHeight = oriented.height;
    cropWidth = (cropHeight * targetAspect).round();
  } else {
    cropWidth = oriented.width;
    cropHeight = (cropWidth / targetAspect).round();
  }
  cropWidth = cropWidth.clamp(1, oriented.width).toInt();
  cropHeight = cropHeight.clamp(1, oriented.height).toInt();
  final x = ((oriented.width - cropWidth) / 2).floor();
  final y = ((oriented.height - cropHeight) / 2).floor();

  final cropped = img.copyCrop(
    oriented,
    x: x,
    y: y,
    width: cropWidth,
    height: cropHeight,
  );
  final resized = img.copyResize(
    cropped,
    width: width,
    height: height,
    interpolation: img.Interpolation.cubic,
  );
  return Uint8List.fromList(img.encodeJpg(resized, quality: 92));
}

/// 相机拍照用：居中裁剪为 3:4，保留裁剪后的原始分辨率，不缩放。
Future<Uint8List> cropImageForCamera(Uint8List bytes) {
  return compute(_cropCameraIsolate, bytes);
}

Uint8List _cropCameraIsolate(Uint8List bytes) {
  return cropImageToAspectBytes(bytes);
}

/// 纯函数版本：按目标宽高比居中裁剪，只裁剪不缩放，便于单测和相机复用。
Uint8List cropImageToAspectBytes(
  Uint8List bytes, {
  double aspectRatio = 3 / 4,
  int quality = 95,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('无法读取这张图片');
  }
  final oriented = img.bakeOrientation(decoded);
  final sourceAspect = oriented.width / oriented.height;

  late int cropWidth;
  late int cropHeight;
  if (sourceAspect > aspectRatio) {
    cropHeight = oriented.height;
    cropWidth = (cropHeight * aspectRatio).round();
  } else {
    cropWidth = oriented.width;
    cropHeight = (cropWidth / aspectRatio).round();
  }
  cropWidth = cropWidth.clamp(1, oriented.width).toInt();
  cropHeight = cropHeight.clamp(1, oriented.height).toInt();
  final x = ((oriented.width - cropWidth) / 2).floor();
  final y = ((oriented.height - cropHeight) / 2).floor();

  final cropped = img.copyCrop(
    oriented,
    x: x,
    y: y,
    width: cropWidth,
    height: cropHeight,
  );
  return Uint8List.fromList(img.encodeJpg(cropped, quality: quality));
}

/// 将任意比例视频居中裁剪为固定 3:4，并缩放到 720×960。
///
/// 先产出临时裁剪视频，再交给现有 VideoResultScreen 烧录水印。
Future<void> cropVideoForWatermark({
  required String inputPath,
  required String outputPath,
}) async {
  final input = File(inputPath);
  if (!await input.exists()) {
    throw StateError('选择的视频不存在');
  }
  final output = File(outputPath);
  if (await output.exists()) await output.delete();

  final command =
      '-y -hide_banner -loglevel error -filter_threads 2 -threads 2 '
      '-i ${_quote(inputPath)} '
      '-vf "scale=$kWatermarkVideoWidth:$kWatermarkVideoHeight:'
      'force_original_aspect_ratio=increase,'
      'crop=$kWatermarkVideoWidth:$kWatermarkVideoHeight,setsar=1" '
      '-c:v mpeg4 -q:v 3 -c:a aac -b:a 96k -ar 44100 '
      '-movflags +faststart ${_quote(outputPath)}';

  final completer = Completer<FFmpegSession>();
  final started = await FFmpegKit.executeAsync(command, (session) {
    if (!completer.isCompleted) completer.complete(session);
  });
  final FFmpegSession completed;
  try {
    completed = await completer.future.timeout(const Duration(minutes: 8));
  } on TimeoutException {
    await FFmpegKit.cancel(started.getSessionId());
    throw StateError('视频裁剪超时，请换一个更短的视频重试');
  }
  final code = await completed.getReturnCode();
  if (!ReturnCode.isSuccess(code) || !await output.exists()) {
    final logs = await completed.getOutput();
    debugPrint('视频裁剪失败：$logs');
    throw StateError('视频裁剪失败，请换一个视频重试');
  }
  if ((await output.length()) == 0) {
    throw StateError('视频裁剪结果为空');
  }
}

String _quote(String path) => "'${path.replaceAll("'", "'\\''")}'";
