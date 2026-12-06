import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../assist/assistant_settings.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// 28P-k Settings → Assistant (V1b, the phone): whether Delve is the default
/// digital assistant (a button to the system's page – an app cannot ask for
/// the role with a dialog), the voice (V3: kept until it comes), the screen.
class AssistantSettingsScreen extends ConsumerStatefulWidget {
  const AssistantSettingsScreen({super.key});

  @override
  ConsumerState<AssistantSettingsScreen> createState() =>
      _AssistantSettingsScreenState();
}

class _AssistantSettingsScreenState
    extends ConsumerState<AssistantSettingsScreen> {
  AssistantSettings? _s;
  bool _loaded = false;

  // back from the system's page: Delve may be the default now
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await ref.read(assistantPlatformProvider).state();
    if (!mounted) return;
    setState(() {
      _s = s;
      _loaded = true;
    });
    ref.invalidate(assistantSettingsProvider);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _set(AssistantSwitch w, {required bool on}) async {
    final before = _s;
    if (before == null || before.of(w) == on) return;
    final l = AppLocalizations.of(context);
    setState(() => _s = before.copyWith(w, on: on));
    final after = await ref.read(assistantPlatformProvider).set(w, on: on);
    if (!mounted) return;
    setState(() => _s = after ?? before);
    if (after == null) _snack(l.assistantSaveFailed);
    ref.invalidate(assistantSettingsProvider);
  }

  Future<void> _openSystem() async {
    final l = AppLocalizations.of(context);
    final opened = await ref.read(assistantPlatformProvider).openSystem();
    if (!opened) _snack(l.assistantSystemFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = _s;
    return SubPage(
      title: l.settingsAssistant,
      child: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : s == null
          ? Padding(
              padding: const EdgeInsets.all(DelveTokens.space4),
              child: Align(
                alignment: Alignment.topCenter,
                child: StatusBanner(
                  key: const Key('assistant.unavailable'),
                  kind: StatusKind.info,
                  icon: DelveIcons.info,
                  text: l.assistantUnavailable,
                ),
              ),
            )
          : _list(context, l, s),
    );
  }

  Widget _list(BuildContext context, AppLocalizations l, AssistantSettings s) {
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    final isDefault = s.isDefault == true;
    Widget toggle(
      AssistantSwitch w, {
      required IconData icon,
      required String title,
      required String subtitle,
    }) => SwitchListTile(
      key: Key('assistant.${w.key}'),
      secondary: SymbolIcon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      value: s.of(w),
      onChanged: context.toggling((on) => unawaited(_set(w, on: on))),
    );

    return ListView(
      key: const Key('assistant.list'),
      padding: const EdgeInsets.only(
        top: DelveTokens.space4,
        bottom: DelveTokens.space8,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
          child: SurfaceCard(
            key: const Key('assistant.status'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusText(
                  kind: isDefault ? StatusKind.ok : StatusKind.info,
                  icon: isDefault ? DelveIcons.ok : DelveIcons.info,
                  label: isDefault
                      ? l.assistantIsDefault
                      : l.assistantNotDefault,
                ),
                const SizedBox(height: DelveTokens.space2),
                Text(
                  isDefault
                      ? l.assistantIsDefaultText
                      : l.assistantNotDefaultText,
                  style: muted,
                ),
                const SizedBox(height: DelveTokens.space3),
                FilledButton.tonal(
                  key: const Key('assistant.openSystem'),
                  onPressed: () => unawaited(_openSystem()),
                  child: Text(l.assistantOpenSystem),
                ),
              ],
            ),
          ),
        ),
        _Section(l.assistantVoice),
        toggle(
          AssistantSwitch.listenWhenOpened,
          icon: DelveIcons.mic,
          title: l.assistantListen,
          subtitle: l.assistantListenSub,
        ),
        toggle(
          AssistantSwitch.sendWhatISaid,
          icon: DelveIcons.send,
          title: l.assistantSendSpoken,
          subtitle: l.assistantSendSpokenSub,
        ),
        toggle(
          AssistantSwitch.readAloud,
          icon: DelveIcons.volume,
          title: l.assistantReadAloud,
          subtitle: l.assistantReadAloudSub,
        ),
        _Section(l.assistantScreen),
        toggle(
          AssistantSwitch.seeScreen,
          icon: DelveIcons.screenShare,
          title: l.assistantSeeScreen,
          subtitle: l.assistantSeeScreenSub,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space4,
            DelveTokens.space3,
            DelveTokens.space4,
            DelveTokens.space1,
          ),
          child: Text(
            l.assistantWhenAttached,
            style: context.text.labelLarge!.copyWith(
              color: s.seeScreen
                  ? context.colors.onSurfaceVariant
                  : context.delve.textDisabled,
            ),
          ),
        ),
        _Choice(
          key: const Key('assistant.attach.shot'),
          title: l.assistScreenMenuShot,
          subtitle: l.assistantShotSub,
          selected: s.screenshot,
          onTap: s.seeScreen
              ? () => unawaited(_set(AssistantSwitch.screenshot, on: true))
              : null,
        ),
        _Choice(
          key: const Key('assistant.attach.text'),
          title: l.assistScreenMenuText,
          subtitle: l.assistantTextSub,
          selected: !s.screenshot,
          onTap: s.seeScreen
              ? () => unawaited(_set(AssistantSwitch.screenshot, on: false))
              : null,
        ),
        // to set the opening's jump to the phone's buzz (12-04)
        if (s.lastOpening case final times?) ...[
          _Section(l.assistantLastOpening),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
            child: SelectableText(
              times,
              key: const Key('assistant.lastOpening'),
              style: DelveText.monoSmall.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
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

/// One of the two answers to "When attached, send": a radio row.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final enabled = onTap != null;
    final disabled = context.delve.textDisabled;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: ListTile(
        enabled: enabled,
        onTap: onTap,
        leading: SymbolIcon(
          selected ? DelveIcons.radioOn : DelveIcons.radioOff,
          color: !enabled
              ? disabled
              : selected
              ? context.delve.signal
              : cs.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }
}
