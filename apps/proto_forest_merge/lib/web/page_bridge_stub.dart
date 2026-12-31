import 'intro_controls.dart';

export 'intro_controls.dart';

void exposeIntroControls(IntroControls controls) =>
    IntroControls.current = controls;

void reportIntro({required bool active, required String line}) {}

bool takeSkipIntroRequest() => false;

void showPageError(String message) {}
