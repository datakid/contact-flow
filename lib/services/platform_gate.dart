import 'package:flutter/foundation.dart';

class PlatformGate {
  static bool get callLog =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
}
