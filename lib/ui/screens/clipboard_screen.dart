import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../terminal/desktop_clipboard.dart';
import '../../terminal/terminal_providers.dart';
import '../../terminal/terminal_service.dart';
import '../../theme/delve_theme.dart';
import '../widgets/clipboard_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// More → Clipboard (DA1): this phone's clipboard to the desktop and the
/// desktop's here, and the text that went last (kept in memory only).
class ClipboardScreen extends ConsumerStatefulWidget {
  const ClipboardScreen({super.key});

  @override
  ConsumerState<ClipboardScreen> createState() => _ClipboardScreenState();
}

class _ClipboardScreenState extends ConsumerState<ClipboardScreen> {
  late final TerminalService _service = ref.read(terminalServiceProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_service.load());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final last = ref.watch(clipboardSyncProvider.select((v) => v.last));
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    final at = last == null ? '' : DateFormat('HH:mm').format(last.at);
    final note = switch (last?.direction) {
      null => null,
      ClipboardDirection.toDesktop => l.clipLastSent(at),
      ClipboardDirection.toPhone => l.clipLastGot(at),
    };
    return SubPage(
      title: l.moreClipboard,
      child: ListView(
        padding: const EdgeInsets.all(DelveTokens.space4),
        children: [
          ListenableBuilder(
            listenable: _service,
            builder: (context, _) => !_service.ready || _service.config.verified
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: DelveTokens.space4),
                    child: StatusBanner(
                      key: const Key('clipboard.noSetup'),
                      kind: StatusKind.info,
                      icon: DelveIcons.terminal,
                      text: l.clipNoSetup,
                    ),
                  ),
          ),
          Text(l.clipHint, style: muted),
          const SizedBox(height: DelveTokens.space4),
          const ClipboardButtons(),
          const SizedBox(height: DelveTokens.space6),
          SurfaceCard(
            key: const Key('clipboard.last'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardHeader(title: l.clipLastTitle, note: note),
                _LastText(
                  last: last,
                  empty: Text(l.clipNothingYet, style: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The text that went last (H5b-3, Ákos 12-08): sent to the desktop, a
/// copy of it flies up out of the card and fades (with the `whoosh`); taken
/// from it, the text comes down into the card from above (with the `copy`).
/// With animations off, at once.
class _LastText extends StatefulWidget {
  const _LastText({required this.last, required this.empty});

  final ClipboardTransfer? last;

  /// Shown before anything went.
  final Widget empty;

  /// The motion's length; how far the sent copy rises, and how far above
  /// the taken text comes from.
  static const Duration duration = Duration(milliseconds: 320);
  static const double rise = 48;
  static const double drop = 24;

  @override
  State<_LastText> createState() => _LastTextState();
}

class _LastTextState extends State<_LastText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(
      vsync: this,
      duration: _LastText.duration,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(_LastText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final last = widget.last;
    if (last == null || identical(last, oldWidget.last)) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
      return;
    }
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  Text _text(ClipboardTransfer last, {Key? key}) => Text(
    last.text,
    key: key,
    style: DelveText.mono,
    maxLines: 12,
    overflow: TextOverflow.ellipsis,
  );

  @override
  Widget build(BuildContext context) {
    final last = widget.last;
    if (last == null) return widget.empty;
    final text = _text(last, key: const Key('clipboard.last.text'));
    final sent = last.direction == ClipboardDirection.toDesktop;
    return AnimatedBuilder(
      animation: _run,
      builder: (context, _) {
        final t = _run.value;
        final moving = t < 1;
        // taken: it lands on the gentle spring
        final landed = sent ? 1.0 : DelvePageRoute.curve.transform(t);
        // sent: the copy speeds away as it fades
        final away = Curves.easeInCubic.transform(t);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: landed.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -_LastText.drop * (1 - landed)),
                child: text,
              ),
            ),
            if (moving && sent)
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Opacity(
                      key: const Key('clipboard.last.flying'),
                      opacity: (1 - t).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -_LastText.rise * away),
                        child: _text(last),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
