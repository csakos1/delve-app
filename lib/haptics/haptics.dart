import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/platform.dart';
import '../terminal/terminal_providers.dart';

/// The phone's vibration primitives (Android's composition primitives), by
/// the names the Android side takes (`Haptics.kt`). The iPhone draws each
/// with Core Haptics – a tap or a short shaped buzz – and keeps the Pixel's
/// lengths between the steps (`DelveHaptics.swift`, I2).
enum HapticPrimitive {
  click,
  tick,
  lowTick,
  quickRise,
  slowRise,
  quickFall,
  thud,
  spin,
}

/// One step of a recipe: a primitive at a strength (0–1), [delay] ms after
/// the step before it has ended.
@immutable
class HapticStep {
  const HapticStep(this.primitive, this.scale, {this.delay = 0});

  final HapticPrimitive primitive;
  final double scale;
  final int delay;

  HapticStep copyWith({double? scale, int? delay}) =>
      HapticStep(primitive, scale ?? this.scale, delay: delay ?? this.delay);

  /// What the Android side plays: the strength times [gain].
  Map<String, Object> wire(double gain) => {
    'p': primitive.name,
    's': (scale * gain).clamp(0.0, 1.0),
    'd': delay,
  };

  Map<String, Object> toJson() => {'p': primitive.name, 's': scale, 'd': delay};

  static HapticStep? fromJson(Object? json) {
    if (json is! Map) return null;
    final p = HapticPrimitive.values.asNameMap()[json['p']];
    final s = json['s'];
    final d = json['d'];
    if (p == null || s is! num || d is! num) return null;
    return HapticStep(p, s.toDouble().clamp(0.0, 1.0), delay: d.toInt());
  }

  @override
  bool operator ==(Object other) =>
      other is HapticStep &&
      other.primitive == primitive &&
      other.scale == scale &&
      other.delay == delay;

  @override
  int get hashCode => Object.hash(primitive, scale, delay);
}

/// The app's haptic recipes (the motion and haptics plan, H0): what each
/// event feels like. The strengths are starting values; Settings → Haptics
/// tunes them on the phone.
enum HapticRecipe {
  /// A tab, segment, chip or page settles (0.8: Ákos's tuning, H1a).
  segment([HapticStep(HapticPrimitive.tick, 0.8)]),

  /// A key of the terminal's (or the editor's) key row (H3): lighter and
  /// shorter than a segment, for fast typing.
  keypress([HapticStep(HapticPrimitive.tick, 0.35)]),
  toggleOn([HapticStep(HapticPrimitive.click, 0.7)]),
  toggleOff([HapticStep(HapticPrimitive.lowTick, 0.6)]),

  /// A sticky modifier (Ctrl, Alt): armed for the next key, locked (a
  /// double tick, rising), let go.
  armed([HapticStep(HapticPrimitive.tick, 0.6)]),
  locked([
    HapticStep(HapticPrimitive.tick, 0.6),
    HapticStep(HapticPrimitive.tick, 0.8, delay: 50),
  ]),
  unlocked([HapticStep(HapticPrimitive.lowTick, 0.4)]),

  /// The teeth of a drag on its way to a threshold; its strength is the
  /// progress (0.15 → 0.5).
  detent([HapticStep(HapticPrimitive.tick, 0.5)]),

  /// A selection's end moves on by a cell (the terminal's handles): the
  /// finest texture.
  grain([HapticStep(HapticPrimitive.tick, 0.25)]),

  /// A drag crosses its threshold / goes back under it.
  thresholdIn([HapticStep(HapticPrimitive.click, 0.8)]),
  thresholdOut([HapticStep(HapticPrimitive.tick, 0.35)]),

  /// A spring lands; its strength is the spring's speed (0.5 – 1; the top
  /// is Ákos's tuning, H1a).
  snap([HapticStep(HapticPrimitive.lowTick, 1)]),
  pickUp([
    HapticStep(HapticPrimitive.quickRise, 0.5),
    HapticStep(HapticPrimitive.click, 0.6),
  ]),
  drop([HapticStep(HapticPrimitive.lowTick, 0.7)]),

  /// A long press builds up, then fires.
  charge([HapticStep(HapticPrimitive.slowRise, 0.35)]),
  fire([HapticStep(HapticPrimitive.click, 1)]),

  /// A fling reaches the end of a list; its strength is the fling's
  /// (0.2 – 0.8).
  edge([HapticStep(HapticPrimitive.lowTick, 0.8)]),
  send([HapticStep(HapticPrimitive.click, 0.6)]),

  /// A round ink button is pressed (Ákos, #111): the bottom bar's companion
  /// (New chat, Upload) and the Notes page's new-note button.
  press([HapticStep(HapticPrimitive.click, 0.6)]),
  stop([HapticStep(HapticPrimitive.thud, 0.7)]),

  /// Success: two clicks, rising.
  confirm([
    HapticStep(HapticPrimitive.click, 0.5),
    HapticStep(HapticPrimitive.click, 1, delay: 60),
  ]),

  /// Failure: a click and a falling low tick.
  reject([
    HapticStep(HapticPrimitive.click, 1),
    HapticStep(HapticPrimitive.lowTick, 0.5, delay: 70),
  ]),

  /// An approval arrived (the one long recipe).
  attention([
    HapticStep(HapticPrimitive.quickRise, 0.6),
    HapticStep(HapticPrimitive.click, 1, delay: 80),
    HapticStep(HapticPrimitive.click, 1, delay: 60),
  ]),
  copy([
    HapticStep(HapticPrimitive.tick, 0.6),
    HapticStep(HapticPrimitive.tick, 0.4, delay: 40),
  ]),

  /// Sent to the desktop.
  whoosh([HapticStep(HapticPrimitive.quickFall, 0.6)]),

  /// A model came alive.
  wake([
    HapticStep(HapticPrimitive.slowRise, 0.5),
    HapticStep(HapticPrimitive.click, 1),
  ]),

  /// The assistant's disc turns over half way between its faces (H4b).
  roll([HapticStep(HapticPrimitive.lowTick, 0.35)]),

  /// The microphone starts listening / stops by itself: the voice breathes
  /// in and out (H4b; none while it listens).
  listenOn([HapticStep(HapticPrimitive.quickRise, 0.4)]),
  listenOff([HapticStep(HapticPrimitive.quickFall, 0.4)]);

  const HapticRecipe(this.steps);

  /// The starting steps.
  final List<HapticStep> steps;

  /// Dense teeth: dropped in Subtle and when they would crowd another event.
  bool get texture => this == detent || this == grain;

  /// Whether a gesture's strength scales it ([gainFor]).
  bool get scaled => this == detent || this == snap || this == edge;

  /// The gain for a gesture's [strength] (0–1): the progress of a drag, the
  /// speed of a spring or a fling; the others take it as it is.
  double gainFor(double strength) {
    final s = strength.clamp(0.0, 1.0);
    return switch (this) {
      detent => 0.3 + 0.7 * s,
      snap => 0.5 + 0.5 * s,
      edge => 0.25 + 0.75 * s,
      _ => s,
    };
  }
}

/// Settings → Haptics: Full, Subtle (0.6 ×, no teeth) or Off. The phone's own
/// "Touch feedback" switch applies on top.
enum HapticLevel {
  full(1),
  subtle(0.6),
  off(0);

  const HapticLevel(this.gain);
  final double gain;
}

/// The level and the lab's tuning; a recipe not in [tuned] plays its
/// starting steps.
@immutable
class HapticsSettings {
  const HapticsSettings({this.level = HapticLevel.full, this.tuned = const {}});

  final HapticLevel level;
  final Map<HapticRecipe, List<HapticStep>> tuned;

  List<HapticStep> stepsOf(HapticRecipe r) => tuned[r] ?? r.steps;

  HapticsSettings copyWith({
    HapticLevel? level,
    Map<HapticRecipe, List<HapticStep>>? tuned,
  }) => HapticsSettings(level: level ?? this.level, tuned: tuned ?? this.tuned);

  String toJson() => jsonEncode({
    'level': level.name,
    'tuned': {
      for (final e in tuned.entries)
        e.key.name: [for (final s in e.value) s.toJson()],
    },
  });

  /// Unknown recipes and broken steps are left out; a recipe whose number
  /// of steps changed plays its new starting steps.
  static HapticsSettings fromJson(String text) {
    try {
      final json = jsonDecode(text);
      if (json is! Map) return const HapticsSettings();
      final level =
          HapticLevel.values.asNameMap()[json['level']] ?? HapticLevel.full;
      final tuned = <HapticRecipe, List<HapticStep>>{};
      final raw = json['tuned'];
      if (raw is Map) {
        for (final e in raw.entries) {
          final r = HapticRecipe.values.asNameMap()[e.key];
          final list = e.value;
          if (r == null || list is! List) continue;
          final steps = list.map(HapticStep.fromJson).nonNulls.toList();
          if (steps.length != r.steps.length) continue;
          tuned[r] = [
            for (var i = 0; i < steps.length; i++)
              // the primitive is the recipe's, only strength and pause tune
              r.steps[i].copyWith(scale: steps[i].scale, delay: steps[i].delay),
          ];
        }
      }
      return HapticsSettings(level: level, tuned: tuned);
    } on FormatException {
      return const HapticsSettings();
    }
  }
}

/// What plays the recipes: the Android side, or the iPhone's (I2; tests: a
/// fake).
abstract interface class HapticsPlatform {
  /// Plays [steps] (already scaled). The native side's time in µs; null
  /// when nothing played.
  Future<int?> play(List<Map<String, Object>> steps);

  /// What the phone can do (the lab); null where it cannot say.
  Future<Map<Object?, Object?>?> capabilities();

  /// Stops what is playing (a long press let go before it fired).
  Future<void> cancel();
}

class ChannelHapticsPlatform implements HapticsPlatform {
  const ChannelHapticsPlatform();

  static const _channel = MethodChannel('hu.csakos.delve/haptics');

  @override
  Future<int?> play(List<Map<String, Object>> steps) async {
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('play', {
        'steps': steps,
      });
      if (r == null || r['played'] != true) return null;
      return (r['micros'] as num?)?.toInt() ?? 0;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null; // an engine without the channel
    }
  }

  @override
  Future<Map<Object?, Object?>?> capabilities() async {
    try {
      return await _channel.invokeMethod<Map<Object?, Object?>>('capabilities');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<bool>('cancel');
    } on PlatformException {
      // nothing to stop
    } on MissingPluginException {
      // an engine without the channel
    }
  }
}

final hapticsPlatformProvider = Provider<HapticsPlatform>(
  (ref) => const ChannelHapticsPlatform(),
);

/// Settings → Haptics: the key of the level and the tuning in the device's
/// store (the same store as Desktop tools).
const kHapticsStore = 'delve.haptics.v1';

/// Plays the recipes, at the level and with the tuning the phone keeps.
class Haptics extends Notifier<HapticsSettings> {
  /// Two events closer than this: a texture never cuts in, and a second
  /// event is dropped unless what it would cut is a texture.
  static const Duration minGap = Duration(milliseconds: 35);

  static final Stopwatch _clock = Stopwatch()..start();
  int _lastMs = -1 << 30;
  bool _lastTexture = false;
  bool _changed = false;

  /// The stored level and tuning on their way (null once read): the first
  /// haptic of an engine waits for them (H4b, N918) – the assistant's engine
  /// starts fresh with every call, and Off must be off from its first tick.
  Future<void>? _loading;

  @override
  HapticsSettings build() {
    _loading = _load();
    return const HapticsSettings();
  }

  Future<void> _load() async {
    String? stored;
    try {
      stored = await ref.read(terminalStoreProvider).read(kHapticsStore);
    } on Object {
      stored = null; // the store failed: the starting values
    } finally {
      _loading = null;
    }
    if (stored == null || !ref.mounted || _changed) return;
    state = HapticsSettings.fromJson(stored);
  }

  Future<void> _save() async {
    _changed = true;
    try {
      await ref
          .read(terminalStoreProvider)
          .write(kHapticsStore, state.toJson());
    } on Object {
      // not kept: it holds until the app restarts
    }
  }

  Future<void> setLevel(HapticLevel level) async {
    state = state.copyWith(level: level);
    await _save();
  }

  /// The lab: [r]'s steps as tuned on the phone.
  Future<void> tune(HapticRecipe r, List<HapticStep> steps) async {
    state = state.copyWith(tuned: {...state.tuned, r: steps});
    await _save();
  }

  /// The lab: back to [r]'s starting steps.
  Future<void> reset(HapticRecipe r) async {
    state = state.copyWith(tuned: {...state.tuned}..remove(r));
    await _save();
  }

  /// Plays [recipe]; [strength] is a gesture's (0–1, see
  /// [HapticRecipe.gainFor]). [lab]: at full strength whatever the level,
  /// never dropped. The Android side's time in µs; null when nothing played.
  Future<int?> play(
    HapticRecipe recipe, {
    double strength = 1,
    bool lab = false,
  }) async {
    if (!ref.read(platformCapsProvider).haptics) return null;
    if (_loading case final loading?) await loading;
    if (!ref.mounted) return null;
    final s = state;
    final level = lab ? HapticLevel.full : s.level;
    if (recipe.texture && level == HapticLevel.subtle) return null;
    final gain = level.gain * recipe.gainFor(strength);
    if (gain <= 0) return null;
    final now = _clock.elapsedMilliseconds;
    if (!lab &&
        now - _lastMs < minGap.inMilliseconds &&
        (recipe.texture || !_lastTexture)) {
      return null;
    }
    _lastMs = now;
    _lastTexture = recipe.texture;
    return ref.read(hapticsPlatformProvider).play([
      for (final step in s.stepsOf(recipe)) step.wire(gain),
    ]);
  }

  /// Stops what is playing: a `charge` let go before its `fire`.
  Future<void> cancel() async {
    if (!ref.read(platformCapsProvider).haptics) return;
    // after a play still waiting for the stored level (it goes first)
    if (_loading case final loading?) await loading;
    if (!ref.mounted) return;
    await ref.read(hapticsPlatformProvider).cancel();
  }
}

final hapticsProvider = NotifierProvider<Haptics, HapticsSettings>(Haptics.new);

extension HapticsOf on BuildContext {
  /// The haptics, or null outside a provider scope (a bare widget test).
  Haptics? get _haptics =>
      findAncestorWidgetOfExactType<UncontrolledProviderScope>()?.container
          .read(hapticsProvider.notifier);

  /// Plays [recipe] (fire and forget); [strength] as in [Haptics.play].
  void haptic(HapticRecipe recipe, {double strength = 1}) {
    final h = _haptics;
    if (h != null) unawaited(h.play(recipe, strength: strength));
  }

  /// A switch's [onChanged] with its haptic: `toggleOn` / `toggleOff` as the
  /// switch flips (H1a; Android's own switches answer the tap the same
  /// way). Null stays null: a disabled switch says nothing.
  ValueChanged<bool>? toggling(ValueChanged<bool>? onChanged) {
    if (onChanged == null) return null;
    return (on) {
      haptic(on ? HapticRecipe.toggleOn : HapticRecipe.toggleOff);
      onChanged(on);
    };
  }

  /// Stops what is playing (fire and forget).
  void hapticCancel() {
    final h = _haptics;
    if (h != null) unawaited(h.cancel());
  }
}
