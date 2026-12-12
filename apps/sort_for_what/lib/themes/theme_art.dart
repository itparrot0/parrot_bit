// 테마 그림 파일 (2026-12-12): assets/themes/<테마>/ 의 PNG·JPG 를 앱 시작 때 한 번 읽어 둔다.
// 읽기 전이나 못 읽었을 때(테스트 등)는 [ready] 가 false — 테마는 코드로 그린 그림을 쓴다.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

class ThemeArt {
  ThemeArt(this.dir, this.names);

  /// 예: assets/themes/aquarium
  final String dir;

  /// 이름 → 파일 이름
  final Map<String, String> names;
  final Map<String, ui.Image> _img = {};

  bool get ready => _img.length == names.length;

  ui.Image operator [](String name) => _img[name]!;

  Future<void> load() async {
    try {
      for (final e in names.entries) {
        if (_img.containsKey(e.key)) continue;
        final data = await rootBundle.load('$dir/${e.value}');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _img[e.key] = (await codec.getNextFrame()).image;
      }
    } catch (e) {
      debugPrint('ThemeArt $dir: $e');
      _img.clear();
    }
  }
}

final _paint = Paint()..filterQuality = FilterQuality.medium;

/// 그림의 [src] 부분을 [dst] 에 그린다
void drawPart(ui.Canvas canvas, ui.Image img, Rect src, Rect dst) =>
    canvas.drawImageRect(img, src, dst, _paint);

/// 그림으로 [size] 를 빈틈없이 덮는다 (넘치는 쪽은 가운데 기준으로 잘린다)
void drawCover(ui.Canvas canvas, ui.Image img, Size size) {
  final w = img.width.toDouble(), h = img.height.toDouble();
  final s = (size.width / w) > (size.height / h) ? size.width / w : size.height / h;
  final sw = size.width / s, sh = size.height / s;
  drawPart(
    canvas,
    img,
    Rect.fromLTWH((w - sw) / 2, (h - sh) / 2, sw, sh),
    Offset.zero & size,
  );
}
