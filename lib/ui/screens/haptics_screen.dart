import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../haptics/haptics.dart';
import '../../haptics/measure.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/page_scaffolds.dart';

/// The level's name (Settings, the lab).
String hapticLevelName(AppLocalizations l, HapticLevel level) =>
    switch (level) {
      HapticLevel.full => l.hapticsLevelFull,
      HapticLevel.subtle => l.hapticsLevelSubtle,
      HapticLevel.off => l.hapticsLevelOff,
    };

/// Settings → Haptics (H0, the phone): the level (Full / Subtle / Off), and
/// the lab – what the phone can do, every recipe to play and tune, and the
/// measurements the motion slices start from (tap latency, the frame meter,
/// the keyboard's inset). Copy report puts all of it on the clipboard.
class HapticsScreen extends ConsumerStatefulWidget {
  const HapticsScreen({super.key});

  @override
  ConsumerState<HapticsScreen> createState() => _HapticsScreenState();
}

class _HapticsScreenState extends ConsumerState<HapticsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Map<Object?, Object?>? _caps;
  bool _capsLoaded = false;

  /// A gesture's strength per scaled recipe, for Play.
  final _strength = <HapticRecipe, double>{};

  // tap latency: the round trip in ms, the Android side's time in µs
  final _latency = <double>[];
  final _native = <double>[];

  // the keyboard trace
  final _field = FocusNode();
  Ticker? _ticker;
  final _samples = <({int ms, double inset})>[];
  bool _opening = false;
  final _traces = <InsetTrace>[];

  /// The inset (dp) when no trace runs: a change from it starts one.
  double? _restInset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadCaps());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restInset ??= _inset();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _field.dispose();
    _ticker?.dispose();
    super.dispose();
  }

  Future<void> _loadCaps() async {
    final caps = await ref.read(hapticsPlatformProvider).capabilities();
    if (mounted) {
      setState(() {
        _caps = caps;
        _capsLoaded = true;
      });
    }
  }

  Haptics get _haptics => ref.read(hapticsProvider.notifier);

  /// The new level, felt at once (Subtle softer, Off nothing).
  Future<void> _setLevel(HapticLevel level) async {
    await _haptics.setLevel(level);
    if (mounted) context.haptic(HapticRecipe.segment);
  }

  Future<void> _tap() async {
    final clock = Stopwatch()..start();
    final micros = await _haptics.play(HapticRecipe.segment, lab: true);
    clock.stop();
    if (!mounted || micros == null) return;
    setState(() {
      _latency.add(clock.elapsedMicroseconds / 1000);
      _native.add(micros.toDouble());
      if (_latency.length > 20) {
        _latency.removeAt(0);
        _native.removeAt(0);
      }
    });
  }

  double _inset() {
    final view = View.of(context);
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  // the keyboard: the inset at every frame for 1.5 s after it starts to
  // change – however the keyboard opens or closes (the back gesture closes
  // it without taking the focus: H0's report)
  @override
  void didChangeMetrics() {
    if (!mounted || (_ticker?.isActive ?? false)) return;
    final rest = _restInset;
    final now = _inset();
    if (rest == null) {
      _restInset = now;
      return;
    }
    if ((now - rest).abs() <= 0.5) return;
    _samples
      ..clear()
      ..add((ms: 0, inset: rest));
    _opening = now > rest;
    final ticker = _ticker ??= createTicker(_sample);
    unawaited(ticker.start());
  }

  void _sample(Duration elapsed) {
    final inset = _inset();
    _samples.add((ms: elapsed.inMilliseconds, inset: inset));
    if (elapsed >= const Duration(milliseconds: 1500)) {
      _ticker?.stop();
      _restInset = inset;
      setState(() {
        _traces.insert(0, InsetTrace.of(_samples, opening: _opening));
        if (_traces.length > 4) _traces.removeLast();
      });
    }
  }

  String _capsText() {
    final c = _caps;
    if (c == null) return '—';
    final prims = c['primitives'];
    final durations = c['durations'];
    final ios = c['os'] == 'iOS';
    final lines = <String>[
      if (ios) ...[
        // DelveHaptics.swift (I2): each primitive drawn with Core Haptics;
        // the lengths are the Pixel's, the rhythm of the recipes
        '${c['model']} · iOS ${c['version']}',
        'Core Haptics ${c['hasVibrator']} · engine running ${c['running']}',
      ] else ...[
        '${c['model']} · Android API ${c['sdk']}',
        'vibrator ${c['hasVibrator']} · amplitude ${c['amplitudeControl']} · '
            'touch feedback ${c['touchFeedback'] ?? '?'}',
        'envelope effects ${c['envelope'] ?? '?'}'
            '${c['resonantHz'] == null ? '' : ' · resonance ${(c['resonantHz']! as num).round()} Hz'}'
            '${c['qFactor'] == null ? '' : ' · Q ${(c['qFactor']! as num).toStringAsFixed(1)}'}',
      ],
      if (prims is Map)
        for (final p in HapticPrimitive.values)
          '${p.name}: ${prims[p.name] == true ? 'yes' : 'no'}'
              '${durations is Map && durations[p.name] != null ? ' · ${durations[p.name]} ms' : ''}',
    ];
    return lines.join('\n');
  }

  String _latencyText() {
    if (_latency.isEmpty) return '—';
    final rt = spread(_latency);
    final nat = spread(_native);
    return '${_latency.length} taps · round trip p50 '
        '${rt.p50.toStringAsFixed(1)} · max ${rt.max.toStringAsFixed(1)} ms · '
        '${_caps?['os'] == 'iOS' ? 'iOS' : 'Android'} side p50 '
        '${nat.p50.round()} µs';
  }

  String _report(HapticsSettings s, FrameMeterState meter) => [
    'Delve haptics report',
    '',
    '[device]',
    _capsText(),
    '',
    '[level] ${s.level.name}',
    '',
    '[tuned]',
    if (s.tuned.isEmpty)
      'none'
    else
      jsonEncode({
        for (final e in s.tuned.entries)
          e.key.name: [for (final st in e.value) st.toJson()],
      }),
    '',
    '[tap latency]',
    _latencyText(),
    '',
    '[frames]',
    meter.report?.text() ?? '—',
    '',
    '[keyboard]',
    if (_traces.isEmpty) '—' else ..._traces.map((t) => t.text()),
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(hapticsProvider);
    final meter = ref.watch(frameMeterProvider);
    final mono = context.text.bodySmall!.copyWith(
      fontFamily: DelveFonts.mono,
      color: context.delve.textMuted,
    );
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    Widget pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DelveTokens.space4,
        vertical: DelveTokens.space2,
      ),
      child: child,
    );
    return SubPage(
      title: l.settingsHaptics,
      child: ListView(
        padding: const EdgeInsets.only(bottom: DelveTokens.space8),
        children: [
          _Section(l.hapticsSectionLevel),
          pad(
            SegmentedButton<HapticLevel>(
              key: const Key('haptics.level'),
              showSelectedIcon: false,
              segments: [
                for (final level in HapticLevel.values)
                  ButtonSegment(
                    value: level,
                    label: Text(
                      hapticLevelName(l, level),
                      key: Key('haptics.level.${level.name}'),
                    ),
                  ),
              ],
              selected: {s.level},
              onSelectionChanged: (v) => unawaited(_setLevel(v.single)),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: context.colors.primaryContainer,
                selectedForegroundColor: context.colors.onPrimaryContainer,
              ),
            ),
          ),
          pad(
            Text(
              // iOS: no "Touch feedback" setting of the phone's to name
              defaultTargetPlatform == TargetPlatform.iOS
                  ? l.hapticsLevelHintIos
                  : l.hapticsLevelHint,
              style: muted,
            ),
          ),
          _Section(l.hapticsSectionDevice),
          pad(
            Text(
              !_capsLoaded
                  ? '…'
                  : _caps == null
                  ? l.hapticsDeviceUnknown
                  : _capsText(),
              key: const Key('haptics.device'),
              style: mono,
            ),
          ),
          _Section(l.hapticsSectionRecipes),
          for (final r in HapticRecipe.values) _recipe(context, l, s, r, mono),
          _Section(l.hapticsSectionMeasure),
          // tap latency
          ListTile(
            title: Text(l.hapticsLatency),
            subtitle: Text(l.hapticsLatencyHint),
          ),
          pad(
            Listener(
              key: const Key('haptics.latencyPad'),
              onPointerDown: (_) => unawaited(_tap()),
              child: Container(
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(DelveTokens.rlg),
                ),
                child: SymbolIcon(
                  DelveIcons.haptics,
                  color: context.delve.textMuted,
                ),
              ),
            ),
          ),
          pad(
            Text(
              _latencyText(),
              key: const Key('haptics.latency'),
              style: mono,
            ),
          ),
          // the frame meter
          ListTile(
            title: Text(l.hapticsFrames),
            subtitle: Text(l.hapticsFramesHint),
            trailing: FilledButton.tonal(
              key: const Key('haptics.frames'),
              onPressed: () {
                final m = ref.read(frameMeterProvider.notifier);
                if (meter.recording) {
                  m.stop();
                } else {
                  m.start();
                }
              },
              child: Text(
                meter.recording ? l.hapticsFramesStop : l.hapticsFramesStart,
              ),
            ),
          ),
          pad(
            Text(
              meter.recording
                  ? l.hapticsFramesRecording(meter.frames)
                  : meter.report?.text() ?? '—',
              key: const Key('haptics.framesResult'),
              style: mono,
            ),
          ),
          // the keyboard
          ListTile(
            title: Text(l.hapticsKeyboard),
            subtitle: Text(l.hapticsKeyboardHint),
          ),
          pad(
            TextField(
              key: const Key('haptics.keyboardField'),
              focusNode: _field,
              decoration: InputDecoration(hintText: l.hapticsKeyboardField),
            ),
          ),
          pad(
            Text(
              _traces.isEmpty ? '—' : _traces.map((t) => t.text()).join('\n'),
              key: const Key('haptics.keyboard'),
              style: mono,
            ),
          ),
          pad(
            OutlinedButton.icon(
              key: const Key('haptics.copyReport'),
              icon: const SymbolIcon(DelveIcons.copy),
              label: Text(l.hapticsCopyReport),
              onPressed: () async {
                context.haptic(HapticRecipe.copy);
                await Clipboard.setData(ClipboardData(text: _report(s, meter)));
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(l.copied)));
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  /// One recipe: Play, its steps' strength and pause, a gesture's strength
  /// where it has one, Reset once tuned.
  Widget _recipe(
    BuildContext context,
    AppLocalizations l,
    HapticsSettings s,
    HapticRecipe r,
    TextStyle mono,
  ) {
    final steps = s.stepsOf(r);
    final tuned = s.tuned.containsKey(r);
    final strength = _strength[r] ?? 1;
    void set(int i, HapticStep step) =>
        unawaited(_haptics.tune(r, [...steps]..[i] = step));
    return ExpansionTile(
      key: Key('haptics.recipe.${r.name}'),
      title: Text(r.name, style: context.text.bodyLarge),
      subtitle: Text(
        steps
            .map(
              (st) =>
                  '${st.delay > 0 ? '+${st.delay} ' : ''}'
                  '${st.primitive.name} ${st.scale.toStringAsFixed(2)}',
            )
            .join(' · '),
        style: mono,
      ),
      trailing: IconButton(
        key: Key('haptics.play.${r.name}'),
        tooltip: l.hapticsPlay,
        icon: const SymbolIcon(DelveIcons.play),
        onPressed: () =>
            unawaited(_haptics.play(r, strength: strength, lab: true)),
      ),
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _SliderRow(
            label: '${steps[i].primitive.name} · ${l.hapticsStrength}',
            value: steps[i].scale,
            text: steps[i].scale.toStringAsFixed(2),
            onChanged: (v) => set(i, steps[i].copyWith(scale: v)),
          ),
          if (i > 0)
            _SliderRow(
              label: l.hapticsPause,
              value: steps[i].delay / 200,
              text: '${steps[i].delay} ms',
              onChanged: (v) =>
                  set(i, steps[i].copyWith(delay: (v * 200).round())),
            ),
        ],
        if (r.scaled)
          _SliderRow(
            label: l.hapticsGesture,
            value: strength,
            text: strength.toStringAsFixed(2),
            onChanged: (v) => setState(() => _strength[r] = v),
          ),
        if (tuned)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: DelveTokens.space4),
              child: TextButton(
                key: Key('haptics.reset.${r.name}'),
                onPressed: () => unawaited(_haptics.reset(r)),
                child: Text(l.hapticsReset),
              ),
            ),
          ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.text,
    required this.onChanged,
  });

  final String label;
  final double value;
  final String text;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
    child: Row(
      children: [
        SizedBox(width: 132, child: Text(label, style: context.text.bodySmall)),
        Expanded(
          child: Slider(value: value.clamp(0.0, 1.0), onChanged: onChanged),
        ),
        SizedBox(
          width: 56,
          child: Text(
            text,
            textAlign: TextAlign.end,
            style: context.text.bodySmall!.copyWith(
              fontFamily: DelveFonts.mono,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DelveTokens.space4,
      DelveTokens.space6,
      DelveTokens.space4,
      DelveTokens.space2,
    ),
    child: Semantics(
      header: true,
      child: Text(
        label.toUpperCase(),
        style: context.text.labelMedium!.copyWith(
          color: context.delve.textMuted,
          letterSpacing: 1.2,
        ),
      ),
    ),
  );
}
