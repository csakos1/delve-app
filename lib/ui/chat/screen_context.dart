import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../api/models/models.dart';
import '../../app/layout.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/layers.dart' show showDesktopDialog;
import '../widgets/delve_sheet.dart';
import '../widgets/page_scaffolds.dart';

/// "Screen · Firefox · hardverapro.hu" – what a context's tag says.
String screenContextLabel(AppLocalizations l, MessageContext c) => [
  l.assistScreenChip(c.app ?? c.package ?? l.assistScreenThisApp),
  ?c.site,
].join(' · ');

/// The phone screen that went with a question (V2b): a tag above the user's
/// bubble – the screen mark and "Screen · ‹app› · ‹site›"; a tap shows what
/// went (the app, the page, the time, the text).
class ScreenContextTag extends StatelessWidget {
  const ScreenContextTag({super.key, required this.screen});

  final MessageContext screen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Material(
      key: const Key('msg.screen'),
      color: Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: cs.outlineVariant, width: DelveTokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => unawaited(showScreenContextSheet(context, screen)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SymbolIcon(
                DelveIcons.screenShare,
                size: DelveTokens.iconSm,
                color: cs.onSurfaceVariant,
              ),
              const SizedBox(width: DelveTokens.space1),
              Flexible(
                child: Text(
                  screenContextLabel(l, screen),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What went: a bottom sheet on the phone, a dialog on the desktop.
Future<void> showScreenContextSheet(BuildContext context, MessageContext c) {
  if (DesktopLayout.of(context)) {
    return showDesktopDialog<void>(
      context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: ScreenContextDetails(screen: c),
      ),
    );
  }
  return showDelveSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space6,
        0,
        DelveTokens.space6,
        DelveTokens.space4,
      ),
      child: ScreenContextDetails(screen: c),
    ),
  );
}

/// The sheet's body: the app, the page, the time; the text (scrolls, can be
/// selected), a note when there was more; Copy.
class ScreenContextDetails extends StatelessWidget {
  const ScreenContextDetails({super.key, required this.screen});

  final MessageContext screen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final muted = context.text.bodySmall!.copyWith(
      color: context.delve.textMuted,
    );
    final at = screen.seenAt;
    final head = [
      screen.app ?? screen.package ?? l.assistScreenThisApp,
      if (screen.app != null && screen.package != null) screen.package!,
      if (at != null) DateFormat('d MMM, HH:mm').format(at),
    ].join(' · ');
    final text = screen.text.trim();
    return Column(
      key: const Key('screen.details'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.screenContextTitle, style: context.text.titleMedium),
        const SizedBox(height: DelveTokens.space1),
        Text(head, style: muted),
        if (screen.url case final url?) ...[
          const SizedBox(height: DelveTokens.space1),
          SelectableText(
            url,
            key: const Key('screen.url'),
            maxLines: 2,
            style: muted,
          ),
        ],
        const SizedBox(height: DelveTokens.space3),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.55,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.surfaceContainer,
                borderRadius: BorderRadius.circular(DelveTokens.rmd),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(DelveTokens.space3),
                child: SizedBox(
                  width: double.infinity,
                  child: text.isEmpty
                      ? Text(l.screenContextNoText, style: muted)
                      : SelectableText(
                          text,
                          key: const Key('screen.text'),
                          style: context.text.bodyMedium,
                        ),
                ),
              ),
            ),
          ),
        ),
        if (screen.truncated) ...[
          const SizedBox(height: DelveTokens.space2),
          Text(l.screenContextTruncated, style: muted),
        ],
        if (text.isNotEmpty) ...[
          const SizedBox(height: DelveTokens.space3),
          FilledButton.tonalIcon(
            key: const Key('screen.copy'),
            icon: const SymbolIcon(DelveIcons.copy, size: 18),
            label: Text(l.screenContextCopy),
            onPressed: () {
              context.haptic(HapticRecipe.copy);
              unawaited(Clipboard.setData(ClipboardData(text: text)));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(l.chatCopied)));
            },
          ),
        ],
      ],
    );
  }
}
