import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app/features/products/products_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تصغير صورة منتج كبيرة ينتج صورة صغيرة قابلة للعرض', () async {
    final Uint8List original = await File('a.jpg').readAsBytes();
    final Uint8List small = await downscaleProductImage(original);
    expect(small, isNotEmpty);
    expect(small.length, lessThanOrEqualTo(700 * 1024));
    final ui.Codec codec = await ui.instantiateImageCodec(small);
    final ui.FrameInfo frame = await codec.getNextFrame();
    expect(frame.image.width, lessThanOrEqualTo(720));
    frame.image.dispose();
    codec.dispose();
  });

  test('بيانات تالفة ترمي خطأ يُلتقط ولا تنهار الواجهة', () async {
    expect(
      () => downscaleProductImage(Uint8List.fromList(<int>[1, 2, 3])),
      throwsA(anything),
    );
  });
}
