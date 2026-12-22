import 'watermark_data.dart';

/// 一段待合成水印的录像。时间、坐标、地址等已冻结在 [snapshot] 中。
class VideoCaptureRequest {
  const VideoCaptureRequest({
    required this.rawVideoPath,
    required this.snapshot,
    required this.duration,
  });

  final String rawVideoPath;
  final CaptureSnapshot snapshot;
  final Duration duration;
}
