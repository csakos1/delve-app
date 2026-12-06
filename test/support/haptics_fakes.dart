import 'package:delve/haptics/haptics.dart';

/// The Android side of the haptics (no platform channel): what was played.
class FakeHaptics implements HapticsPlatform {
  FakeHaptics({this.caps});

  /// What `capabilities` answers.
  Map<Object?, Object?>? caps;

  /// Every recipe played, as the steps the Android side got.
  final played = <List<Map<String, Object>>>[];

  @override
  Future<int?> play(List<Map<String, Object>> steps) async {
    played.add(steps);
    return 120;
  }

  @override
  Future<Map<Object?, Object?>?> capabilities() async => caps;

  /// How many times what was playing was stopped.
  int cancels = 0;

  @override
  Future<void> cancel() async {
    cancels++;
  }

  /// The recipes played as `primitive strength` steps (for short checks:
  /// `segment` is `tick 0.80`).
  List<String> get names => [
    for (final steps in played)
      steps
          .map((s) => '${s['p']} ${(s['s']! as num).toStringAsFixed(2)}')
          .join(' + '),
  ];
}
