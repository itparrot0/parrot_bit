/// 게임 밖 HTML 층(web/index.html)과 주고받는 다리.
///
/// 인트로 넘기기·건너뛰기 버튼과 오류 문구는 HTML로 그려서, 게임 화면이 멈추거나
/// 터치가 빠져도 동작한다. 웹이 아닌 곳(테스트)에서는 아무것도 하지 않는다.
library;

export 'page_bridge_stub.dart'
    if (dart.library.js_interop) 'page_bridge_web.dart';
