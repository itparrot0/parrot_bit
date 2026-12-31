import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'intro_controls.dart';

export 'intro_controls.dart';

void exposeIntroControls(IntroControls controls) {
  IntroControls.current = controls;
  globalContext['forestNext'] = (() => controls.next()).toJS;
  globalContext['forestSkip'] = (() => controls.skip()).toJS;
}

void reportIntro({required bool active, required String line}) {
  globalContext['forestIntroActive'] = active.toJS;
  globalContext['forestIntroLine'] = line.toJS;
}

bool takeSkipIntroRequest() {
  final v = globalContext['forestSkipRequested'];
  globalContext['forestSkipRequested'] = false.toJS;
  return v != null && v.dartify() == true;
}

void showPageError(String message) {
  final f = globalContext['forestShowError'];
  if (f != null && f.isA<JSFunction>()) {
    (f as JSFunction).callAsFunction(null, message.toJS);
  }
}
