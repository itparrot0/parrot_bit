import 'package:core_utils/core_utils.dart';
import 'package:test/test.dart';

void main() {
  test('같은 시드는 같은 수열, 다른 시드는 다른 수열', () {
    final a = SeededRandom(42), b = SeededRandom(42), c = SeededRandom(43);
    final xs = [for (var i = 0; i < 20; i++) a.nextDouble()];
    expect([for (var i = 0; i < 20; i++) b.nextDouble()], xs);
    expect([for (var i = 0; i < 20; i++) c.nextDouble()], isNot(xs));
  });

  test('mulberry32 기준값과 같다 (자바스크립트 구현과 같은 수열)', () {
    // JS: mulberry32(1)() 의 처음 세 값
    final r = SeededRandom(1);
    expect(r.nextDouble(), closeTo(0.6270739405881613, 1e-12));
    expect(r.nextDouble(), closeTo(0.002735721180215478, 1e-12));
    expect(r.nextDouble(), closeTo(0.5274470399599522, 1e-12));
  });

  test('nextInt 는 범위 안, shuffle 은 원소를 그대로 둔다', () {
    final r = SeededRandom(7);
    for (var i = 0; i < 1000; i++) {
      final v = r.nextInt(5);
      expect(v, inInclusiveRange(0, 4));
    }
    final l = r.shuffle([for (var i = 0; i < 30; i++) i]);
    expect(l.toSet(), {for (var i = 0; i < 30; i++) i});
  });
}
