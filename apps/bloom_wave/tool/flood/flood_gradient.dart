// 그림 모양은 그대로 두고, 색마다 밝기 그라데이션(계단)으로 나눠 색 수를 늘린다 (2026-12-03).
//   같은 색 칸들을 빛 방향으로 k 띠로 나누고 띠마다 밝기만 다른 색을 준다.
//   목표 색 수가 될 때까지 (칸 수 / 띠 수) 가 가장 큰 색부터 한 띠씩 더 나눈다.
import 'dart:math' as math;

/// 빛 방향: 위→아래, 왼쪽 위→오른쪽 아래, 오른쪽 위→왼쪽 아래, 가운데→바깥
enum Light { top, diagTL, diagTR, radial }

/// 띠 하나에 최소 칸 수
const minBand = 3;

/// 띠 사이 밝기 간격 (HSL L)
const lStep = 0.15;

class Graded {
  Graded(this.palette, this.cells);
  final List<String> palette;
  final List<int> cells;
}

Graded gradient(
  int w,
  int h,
  List<int> cells,
  List<String> palette,
  int target,
  Light light,
) {
  final n = palette.length;
  final members = [
    for (var c = 0; c < n; c++)
      [
        for (var i = 0; i < cells.length; i++)
          if (cells[i] == c) i,
      ],
  ];
  // 칸마다 빛 방향 값 (작을수록 밝다)
  final cx = (w - 1) / 2, cy = (h - 1) / 2;
  double proj(int i) {
    final x = i % w, y = i ~/ w;
    return switch (light) {
      Light.top => y.toDouble(),
      Light.diagTL => (x + y).toDouble(),
      Light.diagTR => (w - 1 - x + y).toDouble(),
      Light.radial => math.sqrt(math.pow(x - cx, 2) + math.pow(y - cy, 2)),
    };
  }

  // 색 c 를 k 띠로 나눴을 때 칸마다 띠 번호 (나눌 수 없으면 null)
  List<int>? bands(int c, int k) {
    final m = members[c];
    if (m.isEmpty) return null;
    final ps = [for (final i in m) proj(i)];
    final lo = ps.reduce(math.min), hi = ps.reduce(math.max);
    if (hi - lo < k - 1) return null; // 띠마다 적어도 한 줄
    final out = [
      for (final p in ps) math.min(k - 1, ((p - lo) / (hi - lo + 1e-9) * k).floor()),
    ];
    final count = List.filled(k, 0);
    for (final b in out) {
      count[b]++;
    }
    if (count.any((v) => v < minBand)) return null;
    return out;
  }

  final k = List.filled(n, 1);
  final split = <int, List<int>>{};
  var total = members.where((m) => m.isNotEmpty).length;
  while (total < target) {
    int? best;
    var bestScore = -1.0;
    for (var c = 0; c < n; c++) {
      if (members[c].isEmpty || k[c] >= 4) continue;
      final s = members[c].length / k[c];
      if (s > bestScore && bands(c, k[c] + 1) != null) {
        bestScore = s;
        best = c;
      }
    }
    if (best == null) break;
    k[best]++;
    split[best] = bands(best, k[best])!;
    total++;
  }

  // 새 팔레트: 색마다 밝은 띠부터
  final newPal = <String>[];
  final base = List.filled(n, 0);
  for (var c = 0; c < n; c++) {
    if (members[c].isEmpty) continue;
    base[c] = newPal.length;
    newPal.addAll(_shades(palette[c], k[c]));
  }
  final out = List<int>.filled(cells.length, -1);
  for (var c = 0; c < n; c++) {
    final m = members[c];
    final b = split[c];
    for (var j = 0; j < m.length; j++) {
      out[m[j]] = base[c] + (b == null ? 0 : b[j]);
    }
  }
  return Graded(newPal, out);
}

/// hex 색을 밝기만 다르게 k 개로 (밝은 것부터). k=1 이면 원래 색
List<String> _shades(String hex, int k) {
  if (k == 1) return [hex];
  final (hh, s, l) = _toHsl(hex);
  // 원래 밝기를 가운데에 두고 위아래로 펼친 뒤, 범위를 벗어나면 통째로 민다
  var ls = [for (var i = 0; i < k; i++) l + (((k - 1) / 2) - i) * lStep];
  const lo = 0.16, hi = 0.9;
  final top = ls.first, bot = ls.last;
  if (top > hi) ls = [for (final v in ls) v - (top - hi)];
  if (bot < lo) ls = [for (final v in ls) v + (lo - bot)];
  return [for (final v in ls) _fromHsl(hh, s, v.clamp(lo, hi))];
}

(double, double, double) _toHsl(String hex) {
  final v = int.parse(hex.substring(1), radix: 16);
  final r = (v >> 16 & 255) / 255, g = (v >> 8 & 255) / 255, b = (v & 255) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  final l = (mx + mn) / 2;
  if (mx == mn) return (0, 0, l);
  final d = mx - mn;
  final s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  double h;
  if (mx == r) {
    h = (g - b) / d + (g < b ? 6 : 0);
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return (h / 6, s, l);
}

String _fromHsl(double h, double s, double l) {
  double f(double p, double q, double t) {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  }

  double r, g, b;
  if (s == 0) {
    r = g = b = l;
  } else {
    final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    final p = 2 * l - q;
    r = f(p, q, h + 1 / 3);
    g = f(p, q, h);
    b = f(p, q, h - 1 / 3);
  }
  String hx(double v) =>
      (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${hx(r)}${hx(g)}${hx(b)}'.toUpperCase();
}
