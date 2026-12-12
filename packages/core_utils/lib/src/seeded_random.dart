/// 시드가 같으면 어느 플랫폼(모바일·웹)에서나 같은 수열을 내는 난수 (mulberry32).
///
/// 레벨 생성기처럼 "스테이지 번호 → 항상 같은 판"이 필요할 때 쓴다. `dart:math` 의 [Random] 은
/// 시드가 같아도 플랫폼·버전마다 수열이 같다는 보장이 없다. 32비트 곱셈을 16비트로 나눠 계산해
/// 웹(자바스크립트 숫자)에서도 결과가 같다.
class SeededRandom {
  SeededRandom(int seed) : _s = seed & 0xFFFFFFFF;
  int _s;

  static int _imul(int a, int b) {
    final ah = (a >>> 16) & 0xFFFF, al = a & 0xFFFF;
    final bh = (b >>> 16) & 0xFFFF, bl = b & 0xFFFF;
    return (al * bl + ((((ah * bl + al * bh) & 0xFFFF) << 16))) & 0xFFFFFFFF;
  }

  /// [0, 1) 실수
  double nextDouble() {
    _s = (_s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _imul(_s ^ (_s >>> 15), _s | 1);
    t = (t ^ ((t + _imul(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return ((t ^ (t >>> 14)) & 0xFFFFFFFF) / 4294967296;
  }

  /// [0, max) 정수
  int nextInt(int max) => (nextDouble() * max).floor();

  /// 리스트를 제자리에서 섞고 돌려준다 (Fisher–Yates)
  List<T> shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
    return list;
  }
}
