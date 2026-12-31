/// HTML 층의 버튼과 타이머가 부르는 인트로 조작.
class IntroControls {
  const IntroControls({required this.next, required this.skip});

  /// 대사 한 줄 넘기기.
  final void Function() next;

  /// 지금 장면(지도 인트로와 대사) 모두 건너뛰기.
  final void Function() skip;

  /// 마지막으로 등록된 조작 (테스트에서도 부를 수 있게).
  static IntroControls? current;
}
