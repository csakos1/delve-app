import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/platform.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../terminal/desktop_clipboard.dart';
import '../../terminal/terminal_providers.dart';
import '../../terminal/terminal_service.dart';
import '../../theme/delve_theme.dart';
import 'page_scaffolds.dart';

/// Why a transfer failed, for a snackbar.
String clipboardFailureText(AppLocalizations l, ClipboardFailure f) =>
    switch (f.kind) {
      ClipboardFailureKind.noSetup => l.clipNoSetup,
      ClipboardFailureKind.phoneEmpty => l.clipPhoneEmpty,
      ClipboardFailureKind.tooLarge => l.clipTooLarge(f.detail),
      ClipboardFailureKind.unreachable => l.clipUnreachable(f.detail),
      ClipboardFailureKind.noSession => l.clipNoSession,
      ClipboardFailureKind.noTool => l.clipNoTool,
      ClipboardFailureKind.desktopEmpty => l.clipDesktopEmpty,
      ClipboardFailureKind.notText => l.clipNotText,
      ClipboardFailureKind.failed => l.clipFailed(f.detail),
    };

/// One transfer, with its outcome in a snackbar. H4: sent to the desktop
/// `whoosh`, taken from it `copy` (it is on the phone's clipboard now), a
/// failure a soft `reject` (0.5) – each as the outcome is said.
Future<void> runClipboard(
  BuildContext context,
  WidgetRef ref,
  ClipboardDirection direction,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  String text;
  void feel(HapticRecipe recipe, {double strength = 1}) {
    if (context.mounted) context.haptic(recipe, strength: strength);
  }

  try {
    final done = await ref.read(clipboardSyncProvider.notifier).run(direction);
    if (done == null) return;
    final count = done.text.runes.length;
    final sent = direction == ClipboardDirection.toDesktop;
    text = sent ? l.clipSent(count) : l.clipGot(count);
    feel(sent ? HapticRecipe.whoosh : HapticRecipe.copy);
  } on ClipboardFailure catch (f) {
    text = clipboardFailureText(l, f);
    feel(HapticRecipe.reject, strength: 0.5);
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// "From desktop" and "To desktop", side by side; both rest while one runs.
class ClipboardButtons extends ConsumerWidget {
  const ClipboardButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final busy = ref.watch(clipboardSyncProvider.select((v) => v.busy));
    Widget button(
      ClipboardDirection direction,
      IconData icon,
      String label,
      String working,
    ) => Expanded(
      child: SizedBox(
        height: DelveTokens.button,
        child: OutlinedButton.icon(
          key: Key('clipboard.${direction.name}'),
          onPressed: busy == null
              ? () => unawaited(runClipboard(context, ref, direction))
              : null,
          icon: SymbolIcon(icon, size: DelveTokens.iconMd),
          // a narrow phone: the label shrinks before it wraps
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(busy == direction ? working : label),
          ),
        ),
      ),
    );
    // From desktop on the left, To desktop on the right
    return Row(
      children: [
        button(
          ClipboardDirection.toPhone,
          DelveIcons.device,
          l.clipFromDesktop,
          l.clipGetting,
        ),
        const SizedBox(width: DelveTokens.space2),
        button(
          ClipboardDirection.toDesktop,
          DelveIcons.computer,
          l.clipToDesktop,
          l.clipSending,
        ),
      ],
    );
  }
}

/// The Dashboard's quick row: the two buttons, once the terminal is set up
/// (they use its connection); nothing before that.
class ClipboardQuickRow extends ConsumerStatefulWidget {
  const ClipboardQuickRow({super.key});

  @override
  ConsumerState<ClipboardQuickRow> createState() => _ClipboardQuickRowState();
}

class _ClipboardQuickRowState extends ConsumerState<ClipboardQuickRow> {
  late final TerminalService _service = ref.read(terminalServiceProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_service.load());
  }

  @override
  Widget build(BuildContext context) {
    // over SSH like the terminal: hidden without the desktop tools (Linux)
    final tools = ref.watch(desktopToolsProvider);
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        if (!tools || !_service.ready || !_service.config.verified) {
          return const SizedBox.shrink();
        }
        return const Padding(
          key: Key('dashboard.clipboard'),
          padding: EdgeInsets.only(bottom: DelveTokens.space4),
          child: ClipboardButtons(),
        );
      },
    );
  }
}
