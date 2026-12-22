import 'package:flutter/foundation.dart';

/// Where a tapped notification should land. The payload is set when the
/// notification is scheduled, and the same value arrives whether the app was
/// already running or was cold-started by the tap.
class DeepLinks {
  DeepLinks._();

  /// Payloads the app understands.
  static const String morningAzkar = 'azkar:morning';
  static const String eveningAzkar = 'azkar:evening';
  static const String salawatCounter = 'salawat:counter';

  /// Set by the notification callback, consumed once by the app shell.
  static final ValueNotifier<String?> pending = ValueNotifier<String?>(null);

  static void open(String? payload) {
    if (payload == null || payload.isEmpty) return;
    pending.value = payload;
  }

  static void consume() {
    pending.value = null;
  }
}
