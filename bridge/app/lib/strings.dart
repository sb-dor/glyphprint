import 'dart:ui';

/// Interface texts: Russian for a Russian system, English otherwise.
String tr(String en, String ru) =>
    PlatformDispatcher.instance.locale.languageCode == 'ru' ? ru : en;
