import 'package:delve/assist/assistant_settings.dart';

/// The Android side of Settings → Assistant: [state] is what the phone
/// keeps; [available] false is a platform without the assistant.
class FakeAssistant implements AssistantPlatform {
  FakeAssistant({
    this.available = true,
    this.current = const AssistantSettings(isDefault: false),
  });

  bool available;

  /// What the phone keeps (a test may change it, e.g. Delve made the
  /// default outside the app).
  AssistantSettings current;
  int systemOpened = 0;

  /// The phone refuses to save.
  bool failSet = false;

  @override
  Future<AssistantSettings?> state() async => available ? current : null;

  @override
  Future<AssistantSettings?> set(AssistantSwitch s, {required bool on}) async {
    if (!available || failSet) return null;
    current = current.copyWith(s, on: on);
    return current;
  }

  @override
  Future<bool> openSystem() async {
    systemOpened++;
    return available;
  }
}
