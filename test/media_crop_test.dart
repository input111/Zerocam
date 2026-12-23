import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:zerocam_app/services/media_watermark_service.dart';

void main() {
  test('横图会被居中裁剪为 3:4 并缩放到 1080×1440', () {
    final source = img.Image(width: 400, height: 300);
    img.fill(source, color: img.ColorRgb8(120, 140, 160));
    final bytes = Uint8List.fromList(img.encodePng(source));

    final output = cropImageBytes(bytes);
    final decoded = img.decodeImage(output);

    expect(decoded, isNotNull);
    expect(decoded!.width, 1080);
    expect(decoded.height, 1440);
  });

  test('相机照片居中裁剪为 3:4，保留原始裁剪分辨率', () {
    final source = img.Image(width: 400, height: 300);
    img.fill(source, color: img.ColorRgb8(90, 110, 130));
    final bytes = Uint8List.fromList(img.encodePng(source));

    final output = cropImageToAspectBytes(bytes);
    final decoded = img.decodeImage(output);

    expect(decoded, isNotNull);
    expect(decoded!.width, 225);
    expect(decoded.height, 300);
  });

  test('无法解码的图片返回格式错误而不是伪造输出', () {
    expect(
      () => cropImageBytes(Uint8List.fromList([1, 2, 3, 4])),
      throwsFormatException,
    );
  });
}
