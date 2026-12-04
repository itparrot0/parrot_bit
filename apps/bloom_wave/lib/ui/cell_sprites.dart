// 칸 애니메이션 스프라이트 (씨앗 · 발아 · 스킨별 개화).
//
// 파일 규격 (assets/anim/, 자세한 설명은 docs/anim/README.md):
//   seed.png, sprout.png, bloom_<스킨 id>.png, full_<스킨 id>.png — tint 레이어 (회색조, 게임이 칸 색을 곱한다)
//   (full_ = 완성 마무리 연출의 "개화 → 만개", 2026-11-05)
//   seed_<스킨 id>.png, sprout_<스킨 id>.png — 그 스킨 전용 씨앗·발아 (선택, 없으면 공용 seed·sprout, 2026-11-23)
//   같은 이름 + _light.png                      — light 레이어 (선택, 색 없이 그대로 위에 얹는다)
//   같은 이름 + _under.png                      — under 레이어 (선택, 색 없이 tint 보다 먼저 아래에 그린다, 2026-11-29)
//   한 프레임 = 정사각형 한 칸, 가로로 이어 붙인다 → 프레임 수 = 가로 / 세로
//   지금 스킨(튤립·은방울꽃·물망초)은 tool/sprite_import/to_anim.py 가 만든다: tint + under, 프레임 = 칸의 [spriteCellScale] 배
//   anim.json — 시트별 프레임 길이 {"sprout": {"frameMs": 32}, ...} (없으면 32ms)
// 마지막 프레임 = 그 상태의 정지 모습. 파일이 없으면 cell_sprites_gen.dart 의 코드 그림으로 만든다.
// 불러오기 전에는 게임이 예전 코드 그리기(shapes.dart)로 그린다.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'cell_sprites_gen.dart';

const double defaultFrameMs = 32;

/// 스프라이트 한 프레임을 칸의 몇 배로 그리나 (2026-11-29 옆에서 본 꽃 스킨).
/// 프레임 한가운데가 칸 가운데, 식물 밑동이 프레임의 (80, 122)/160 이라 꽃이 칸 위로 솟아 윗줄과 겹친다
const double spriteCellScale = 1.5;

class SpriteSheet {
  SpriteSheet(this.tint, this.light, this.frameMs, {this.under})
    : frames = (tint.width / tint.height).round().clamp(1, 1 << 16),
      size = tint.height.toDouble();
  final ui.Image tint;
  final ui.Image? light;

  /// tint 보다 먼저 그리는 색 없는 레이어 (잎·줄기·씨앗)
  final ui.Image? under;
  final double frameMs;
  final int frames;

  /// 한 프레임 한 변 (px)
  final double size;

  double get durationMs => frames * frameMs;

  /// 시작 뒤 [elapsedMs] 일 때 보일 프레임. 끝나면 마지막 프레임에 머문다
  int frameAt(double elapsedMs) => spriteFrameAt(elapsedMs, frames, frameMs);
}

int spriteFrameAt(double elapsedMs, int frames, double frameMs) {
  if (frames <= 1 || elapsedMs < 0) return 0;
  if (frameMs <= 0) return frames - 1;
  final f = (elapsedMs / frameMs).floor();
  return f >= frames ? frames - 1 : f;
}

/// anim.json 에서 시트의 프레임 길이를 읽는다 (bloom_<스킨> 이 없으면 "bloom" 값, 그것도 없으면 기본값)
double frameMsFor(Map<String, dynamic> manifest, String sheet) {
  num? read(String k) {
    final v = manifest[k];
    return v is Map ? v['frameMs'] as num? : null;
  }

  final group = sheet.startsWith('bloom_')
      ? 'bloom'
      : sheet.startsWith('full_')
      ? 'full'
      : sheet.startsWith('sprout_')
      ? 'sprout'
      : sheet.startsWith('seed_')
      ? 'seed'
      : null;
  return (read(sheet) ?? (group != null ? read(group) : null))?.toDouble() ??
      defaultFrameMs;
}

/// 물뿌리개 그림 세 레이어 (2026-11-29, assets/can/ — 원본은 design/can/). under → tint(물 색을 곱함) → light 순서로 그린다
class CanSprite {
  CanSprite(this.under, this.tint, this.light);
  final ui.Image under, tint, light;

  /// 그림 크기에 대한 비율: 꼭지(물이 나오는 곳), 몸통 가운데(기울이는 축)
  static const spout = ui.Offset(0.151, 0.329);
  static const pivot = ui.Offset(0.528, 0.521);

  /// 물을 줄 때 기울이는 각도 (반시계 35°)
  static const tilt = -35 * 3.141592653589793 / 180;

  double get aspect => tint.height / tint.width;
}

/// 화단 그림 (2026-12-03, assets/bed/ — 원본 시트는 design/bed/bed_sheet.png).
/// soil 은 이음매 없이 반복되는 흙 질감, detail 은 그 무늬만 뽑은 회색 (색 흙 위에 overlay),
/// 나머지는 울타리 조각 (가로·세로·네 모서리)
class BedArt {
  BedArt(
    this.soil,
    this.detail,
    this.h,
    this.v,
    this.tl,
    this.tr,
    this.bl,
    this.br,
    this.ice,
    this.glass,
    this.post,
    this.seed,
  );

  /// 칸 색 씨앗 (seed_tulip_under 를 밝은 회색으로): 그 칸 색을 곱해 흙 가운데에 찍는다
  final ui.Image seed;
  final ui.Image soil, detail, h, v, tl, tr, bl, br;

  /// 울타리 기둥 하나 (fence_h 에서 잘라 냄): 그림 모양 둘레가 꺾이는 곳에 세운다
  final ui.Image post;

  /// 반투명 얼음 덮개 (원본 design/bed/bed_sheet2.png): ice = 서리 테 포함 한 장, glass = 그 가운데 유리
  final ui.Image ice, glass;

  /// ice 그림의 서리 테 두께 (원본 픽셀)
  static const double iceRim = 58;
}

class CellSprites {
  CellSprites({this.bundle});

  /// 화단 흙·울타리 (없으면 null — 그때 게임은 나무 테를 코드로 그린다)
  BedArt? bed;
  Future<void>? _bedLoading;

  Future<void> ensureBed() => _bedLoading ??= () async {
    await _prepare();
    final names = ['soil', 'soil_detail', 'fence_h', 'fence_v'];
    names.addAll(['corner_tl', 'corner_tr', 'corner_bl', 'corner_br']);
    names.addAll(['ice', 'ice_glass', 'fence_post', 'seed_mark']);
    final imgs = [
      for (final n in names) await _png('assets/bed/$n.png', quiet: true),
    ];
    if (imgs.every((i) => i != null)) {
      final a = imgs.cast<ui.Image>();
      bed = BedArt(
        a[0],
        a[1],
        a[2],
        a[3],
        a[4],
        a[5],
        a[6],
        a[7],
        a[8],
        a[9],
        a[10],
        a[11],
      );
    }
  }();

  /// 물뿌리개 (없으면 null — 그때 게임은 물줄기만 그린다)
  CanSprite? can;
  Future<void>? _canLoading;

  Future<void> ensureCan() => _canLoading ??= () async {
    await _prepare();
    final under = await _png('assets/can/can_under.png', quiet: true);
    final tint = await _png('assets/can/can.png', quiet: true);
    final light = await _png('assets/can/can_light.png', quiet: true);
    if (under != null && tint != null && light != null) {
      can = CanSprite(under, tint, light);
    }
  }();
  static final CellSprites instance = CellSprites();

  /// 테스트용 (없으면 rootBundle)
  final AssetBundle? bundle;
  AssetBundle get _b => bundle ?? rootBundle;

  final Map<String, SpriteSheet> _sheets = {};
  final Map<String, Future<void>> _loading = {};
  Map<String, dynamic>? _manifest;

  /// 번들에 든 파일 목록 (없는 파일은 요청하지 않는다 — 웹에서 404 방지). 못 읽으면 null = 일단 요청
  Set<String>? _assets;
  bool _assetsRead = false;

  /// 공용 씨앗·발아 시트 (스킨 전용 시트가 없는 스킨이 쓴다)
  SpriteSheet? get seed => _sheets['seed'];
  SpriteSheet? get sprout => _sheets['sprout'];

  /// 이 스킨의 씨앗·발아 시트: `seed_스킨`·`sprout_스킨` 파일이 있으면 그것, 없으면 공용 (ensure 뒤에 채워진다)
  SpriteSheet? seedOf(String skinId) => _sheets['seed_$skinId'];
  SpriteSheet? sproutOf(String skinId) => _sheets['sprout_$skinId'];
  SpriteSheet? bloomOf(String skinId) => _sheets['bloom_$skinId'];

  /// 완성 마무리 연출의 "개화 → 만개" 시트
  SpriteSheet? fullOf(String skinId) => _sheets['full_$skinId'];

  /// 이 스킨으로 칸을 그릴 시트가 다 있나
  bool ready(String skinId) =>
      seedOf(skinId) != null &&
      sproutOf(skinId) != null &&
      bloomOf(skinId) != null &&
      fullOf(skinId) != null;

  /// 씨앗·발아·이 스킨의 개화 시트를 (아직이면) 불러온다
  Future<void> ensure(String skinId) => Future.wait([
    _skinned('seed', skinId),
    _skinned('sprout', skinId),
    _get('bloom_$skinId'),
    _get('full_$skinId'),
    ensureCan(),
    ensureBed(),
  ]);

  Future<void> _get(String sheet) =>
      _loading.putIfAbsent(sheet, () => _load(sheet));

  /// `base_스킨` 파일이 있으면 그것을, 없으면 공용 `base` 시트를 그 이름으로 건다
  Future<void> _skinned(String base, String skinId) {
    final sheet = '${base}_$skinId';
    return _loading.putIfAbsent(sheet, () async {
      await _prepare();
      final tint = await _png('assets/anim/$sheet.png', quiet: true);
      if (tint != null) {
        final light = await _png('assets/anim/${sheet}_light.png', quiet: true);
        final under = await _png('assets/anim/${sheet}_under.png', quiet: true);
        _sheets[sheet] = SpriteSheet(
          tint,
          light,
          frameMsFor(_manifest!, sheet),
          under: under,
        );
      } else {
        await _get(base);
        _sheets[sheet] = _sheets[base]!;
      }
    });
  }

  Future<void> _prepare() async {
    _manifest ??= await _readManifest();
    if (!_assetsRead) {
      _assetsRead = true;
      try {
        _assets = (await AssetManifest.loadFromAssetBundle(
          _b,
        )).listAssets().toSet();
      } catch (_) {}
    }
  }

  Future<void> _load(String sheet) async {
    await _prepare();
    final ms = frameMsFor(_manifest!, sheet);
    var tint = await _png('assets/anim/$sheet.png');
    ui.Image? light, under;
    if (tint != null) {
      light = await _png('assets/anim/${sheet}_light.png', quiet: true);
      under = await _png('assets/anim/${sheet}_under.png', quiet: true);
    } else {
      final n = defaultFrames(sheet);
      tint = await renderSheet(sheet, n, light: false);
      light = await renderSheet(sheet, n, light: true);
    }
    _sheets[sheet] = SpriteSheet(tint, light, ms, under: under);
  }

  Future<Map<String, dynamic>> _readManifest() async {
    try {
      return jsonDecode(await _b.loadString('assets/anim/anim.json'))
          as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  Future<ui.Image?> _png(String path, {bool quiet = false}) async {
    if (_assets != null && !_assets!.contains(path)) return null;
    try {
      final data = await _b.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    } catch (e) {
      if (kDebugMode && !quiet && !path.endsWith('_light.png')) {
        debugPrint('cell sprite $path 없음 → 코드 그림 사용');
      }
      return null;
    }
  }
}
