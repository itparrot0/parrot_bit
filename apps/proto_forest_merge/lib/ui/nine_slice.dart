import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 그림 하나를 9조각으로 늘려 그린다. 모서리는 그림 px / [scale] 크기 그대로,
/// [centerSlice] 안쪽만 늘어난다. (말풍선처럼 모서리 장식이 있는 틀에 쓴다.)
class NineSlice extends StatefulWidget {
  const NineSlice({
    super.key,
    required this.asset,
    required this.centerSlice,
    required this.scale,
  });

  final String asset;

  /// 그림 px 기준.
  final Rect centerSlice;

  /// 그림 px → 화면 논리 px 나눗수.
  final double scale;

  @override
  State<NineSlice> createState() => _NineSliceState();
}

class _NineSliceState extends State<NineSlice> {
  ui.Image? _image;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) => setState(() => _image = info.image),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(NineSlice old) {
    super.didUpdateWidget(old);
    if (old.asset != widget.asset) _resolve();
  }

  void _resolve() {
    final stream = AssetImage(
      widget.asset,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _NinePainter(_image, widget.centerSlice, widget.scale),
  );
}

class _NinePainter extends CustomPainter {
  _NinePainter(this.image, this.center, this.scale);
  final ui.Image? image;
  final Rect center;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null) return;
    canvas.save();
    canvas.scale(1 / scale);
    canvas.drawImageNine(
      img,
      center,
      Rect.fromLTWH(0, 0, size.width * scale, size.height * scale),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NinePainter old) =>
      old.image != image || old.center != center || old.scale != scale;
}
