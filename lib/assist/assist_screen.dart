import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api/models/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/widgets/page_scaffolds.dart';

/// What the assistant's call saw of the screen (V1b; `ScreenCapture.kt`):
/// the app on screen, its text – only what was on the screen, at most 6000
/// characters, no passwords –, the page's address when it is surely the page
/// shown, and the screenshot (1024 px on the longer side, JPEG). Nothing of
/// it leaves the phone until Ákos attaches it.
class AssistScreen {
  const AssistScreen({
    required this.state,
    this.package,
    this.app,
    this.url,
    this.text = '',
    this.truncated = false,
    this.jpeg,
    this.screenshotByDefault = true,
  });

  /// `ok`; `off` – Delve's "Let Delve see the screen"; `systemOff` – the
  /// system's Use text from screen / Use screenshot; `blocked` – the app
  /// gave neither (a secure window).
  final String state;
  final String? package;

  /// The app's name (null: not known – the text was not asked for).
  final String? app;
  final String? url;
  final String text;

  /// The text was longer than what is sent.
  final bool truncated;
  final Uint8List? jpeg;

  /// Settings → Assistant → When attached, send: Text and screenshot.
  final bool screenshotByDefault;

  static AssistScreen? fromMap(Map<Object?, Object?>? m) {
    if (m == null) return null;
    final jpeg = m['jpeg'];
    return AssistScreen(
      state: m['state'] as String? ?? 'blocked',
      package: m['package'] as String?,
      app: m['app'] as String?,
      url: m['url'] as String?,
      text: m['text'] as String? ?? '',
      truncated: m['truncated'] as bool? ?? false,
      jpeg: jpeg is Uint8List && jpeg.isNotEmpty ? jpeg : null,
      screenshotByDefault: m['screenshot'] as bool? ?? true,
    );
  }

  bool get hasText => text.trim().isNotEmpty;
  bool get hasShot => jpeg != null;

  /// The page's site, without `www.` (null: no address).
  String? get site {
    final host = url == null ? null : Uri.tryParse(url!)?.host;
    if (host == null || host.isEmpty) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// Why nothing can go with the question; null: something can.
  ScreenUnavailable? unavailable({required bool readsImages}) {
    if (state == 'off' || state == 'systemOff') return ScreenUnavailable.off;
    if (!hasText && !hasShot) return ScreenUnavailable.blocked;
    if (!hasText && !readsImages) return ScreenUnavailable.unreadable;
    return null;
  }

  /// What goes with the question when the server takes it (API 29): the
  /// screen as the message's context; [at]: when the call saw it.
  MessageContext toContext({required DateTime at}) => MessageContext(
    text: text,
    truncated: truncated,
    app: app,
    package: package,
    url: url,
    at: isoWithOffset(at),
  );

  /// Whether the screenshot goes when attached: the choice where both can,
  /// else the one that can.
  bool sendsShot({required bool choice, required bool readsImages}) {
    final canShot = hasShot && readsImages;
    if (!canShot) return false;
    if (!hasText) return true;
    return choice;
  }
}

/// Why the Screen chip cannot attach.
enum ScreenUnavailable {
  /// A switch: Delve's or the system's.
  off,

  /// The app gave neither text nor a screenshot (e.g. a secure window).
  blocked,

  /// Only a screenshot, and the loaded model cannot read images.
  unreadable,
}

/// The name of the file an older server gets the screen's text in (V1b).
const String kScreenMarkdownName = 'screen.md';

/// [t] as ISO 8601 with its UTC offset (`2026-12-01T18:40:05+01:00`).
String isoWithOffset(DateTime t) {
  final local = t.toLocal();
  final offset = local.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  String two(int n) => n.toString().padLeft(2, '0');
  final base = local.toIso8601String().split('.').first;
  return '$base${offset.isNegative ? '-' : '+'}'
      '${two(minutes ~/ 60)}:${two(minutes % 60)}';
}

/// The `screen.md` that goes with the question: what the agent reads.
String screenMarkdown(AssistScreen s, {required bool shot, DateTime? at}) {
  final when = DateFormat('yyyy-MM-dd HH:mm').format(at ?? DateTime.now());
  final app = s.app ?? s.package ?? 'unknown';
  final b = StringBuffer()
    ..writeln('# The phone screen')
    ..writeln()
    ..writeln(
      'What was on the phone screen when the question was asked '
      '(the Delve assistant, called over another app).',
    )
    ..writeln()
    ..writeln(
      '- app: $app'
      '${s.package != null && s.app != null ? ' (${s.package})' : ''}',
    );
  if (s.url != null) b.writeln('- page: ${s.url}');
  b
    ..writeln('- at: $when')
    ..writeln(
      shot
          ? '- screenshot: attached as an image'
          : '- screenshot: not sent (text only)',
    )
    ..writeln();
  if (s.hasText) {
    b
      ..writeln('## Text on the screen')
      ..writeln()
      ..writeln('Top to bottom as the app lays it out; passwords left out.')
      ..writeln()
      ..writeln(s.text.trim());
    if (s.truncated) {
      b
        ..writeln()
        ..writeln('(cut at ${s.text.length} characters)');
    }
  } else {
    b.writeln('No text came from this app - see the screenshot.');
  }
  return b.toString();
}

/// The Screen chip at the left of the chip row (28P-a/b/c): not attached –
/// "Screen · ‹app›" and the menu's chevron; attached – the miniature (or
/// the text mark) on accent-container with "‹app› · ‹site›" and ×;
/// unavailable – greyed, with the reason, not tappable.
class AssistScreenChip extends StatelessWidget {
  const AssistScreenChip({
    super.key,
    required this.screen,
    required this.attached,
    required this.shot,
    this.busy = false,
    this.unavailable,
    required this.onAttach,
    required this.onRemove,
    required this.onMenu,
  });

  final AssistScreen screen;
  final bool attached;

  /// Attached with the screenshot (else text only).
  final bool shot;

  /// Still being uploaded.
  final bool busy;
  final ScreenUnavailable? unavailable;
  final VoidCallback onAttach;
  final VoidCallback onRemove;

  /// The chevron or a long press: the menu, above the chip ([anchor]).
  final void Function(Rect anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final style = context.text.labelLarge!.copyWith(fontSize: 13);
    final app = screen.app ?? l.assistScreenThisApp;
    Rect anchorOf(BuildContext c) {
      final box = c.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return Rect.zero;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final Widget chip;
    if (unavailable case final why?) {
      final disabled = context.delve.textDisabled;
      chip = Container(
        key: const Key('assist.screen.unavailable'),
        height: DelveAssistant.chipHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: ShapeDecoration(
          color: cs.surfaceContainer,
          shape: StadiumBorder(
            side: BorderSide(
              color: cs.outlineVariant,
              width: DelveTokens.hairline,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SymbolIcon(DelveIcons.block, size: 18, color: disabled),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                switch (why) {
                  ScreenUnavailable.off => l.assistScreenOff,
                  ScreenUnavailable.blocked => l.assistScreenBlocked,
                  ScreenUnavailable.unreadable => l.assistScreenUnreadable,
                },
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(color: disabled),
              ),
            ),
          ],
        ),
      );
    } else if (!attached) {
      chip = Builder(
        builder: (c) => Material(
          key: const Key('assist.screen'),
          color: cs.surfaceContainerHigh,
          // elevation-1
          elevation: 3,
          shadowColor: Colors.black,
          shape: StadiumBorder(
            side: BorderSide(
              color: cs.outlineVariant,
              width: DelveTokens.hairline,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onAttach,
            onLongPress: () => onMenu(anchorOf(c)),
            child: SizedBox(
              height: DelveAssistant.chipHeight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 12),
                  SymbolIcon(
                    DelveIcons.screenShare,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Semantics(
                      button: true,
                      label: l.assistScreenAttach,
                      excludeSemantics: true,
                      child: Text(
                        l.assistScreenChip(app),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                  ),
                  _ChipEnd(
                    key: const Key('assist.screen.menu'),
                    icon: DelveIcons.expandMore,
                    color: cs.onSurfaceVariant,
                    tooltip: l.assistScreenOptions,
                    onTap: () => onMenu(anchorOf(c)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final fg = cs.onPrimaryContainer;
      final label = [app, ?screen.site].join(' · ');
      chip = Builder(
        builder: (c) => Material(
          key: const Key('assist.screen.attached'),
          color: cs.primaryContainer,
          elevation: 3,
          shadowColor: Colors.black,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onMenu(anchorOf(c)),
            onLongPress: () => onMenu(anchorOf(c)),
            child: SizedBox(
              height: DelveAssistant.chipHeight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 10),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.8, end: 1),
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOutCubic,
                    builder: (context, k, child) =>
                        Transform.scale(scale: k, child: child),
                    child: shot && screen.jpeg != null
                        ? ScreenMiniature(
                            key: const Key('assist.screen.thumb'),
                            jpeg: screen.jpeg!,
                            size: const Size(13, 29),
                            radius: 4,
                          )
                        : SymbolIcon(DelveIcons.notes, size: 18, color: fg),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      shot ? label : l.assistScreenTextTag(label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(color: fg),
                    ),
                  ),
                  if (busy)
                    const SizedBox(
                      width: 36,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else
                    _ChipEnd(
                      key: const Key('assist.screen.remove'),
                      icon: DelveIcons.close,
                      color: fg,
                      tooltip: l.assistScreenRemove,
                      onTap: onRemove,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    // it comes a moment after the surface (the system hands the screen over)
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        alignment: Alignment.centerLeft,
        child: chip,
      ),
    );
  }
}

/// The chip's trailing icon with its own 36 dp tap area.
class _ChipEnd extends StatelessWidget {
  const _ChipEnd({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: SizedBox(
        width: 36,
        height: DelveAssistant.chipHeight,
        child: Center(child: SymbolIcon(icon, size: 18, color: color)),
      ),
    ),
  );
}

/// The screenshot, small: in the chip (13 × 29) and in the question's tag
/// (11 × 25).
class ScreenMiniature extends StatelessWidget {
  const ScreenMiniature({
    super.key,
    required this.jpeg,
    required this.size,
    required this.radius,
  });

  final Uint8List jpeg;
  final Size size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.memory(
        jpeg,
        width: size.width,
        height: size.height,
        fit: BoxFit.cover,
        cacheWidth: (size.width * dpr).ceil(),
        gaplessPlayback: true,
        errorBuilder: (context, _, _) => SizedBox.fromSize(
          size: size,
          child: ColoredBox(color: context.colors.surfaceContainerHighest),
        ),
      ),
    );
  }
}

/// The Screen menu (28P-b): a 300 dp popover above the chip – Text only /
/// Text and screenshot, each with what it costs; a row that cannot be
/// chosen says why. Returns the choice: true – with the screenshot.
Future<bool?> showScreenMenu(
  BuildContext context, {
  required Rect anchor,
  required AssistScreen screen,
  required bool shot,
  String? noImagesModel,
}) {
  final l = AppLocalizations.of(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 120),
    transitionBuilder: (context, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: child,
    ),
    pageBuilder: (ctx, _, _) {
      final size = MediaQuery.sizeOf(ctx);
      const width = 300.0;
      // under the chip, kept on the screen
      final left = math.max(
        DelveAssistant.sideMargin,
        math.min(anchor.left, size.width - width - DelveAssistant.sideMargin),
      );
      final canText = screen.hasText;
      final canShot = screen.hasShot && noImagesModel == null;
      final String shotSub;
      if (!screen.hasShot) {
        shotSub = l.assistScreenMenuNoShot;
      } else if (noImagesModel != null) {
        shotSub = l.modelCantReadImages(noImagesModel);
      } else {
        shotSub = l.assistScreenMenuShotSub;
      }
      return Stack(
        children: [
          Positioned(
            left: left,
            width: width,
            bottom: size.height - anchor.top + 8,
            child: _ScreenMenu(
              rows: [
                _MenuRow(
                  key: const Key('assist.screen.menu.text'),
                  title: l.assistScreenMenuText,
                  subtitle: canText
                      ? l.assistScreenMenuTextSub(screen.text.trim().length)
                      : l.assistScreenMenuNoText,
                  selected: !shot,
                  onTap: canText ? () => Navigator.of(ctx).pop(false) : null,
                ),
                _MenuRow(
                  key: const Key('assist.screen.menu.shot'),
                  title: l.assistScreenMenuShot,
                  subtitle: shotSub,
                  selected: shot,
                  onTap: canShot ? () => Navigator.of(ctx).pop(true) : null,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _ScreenMenu extends StatelessWidget {
  const _ScreenMenu({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Material(
      key: const Key('assist.screen.menuSheet'),
      color: cs.surfaceContainerHigh,
      elevation: 6,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant, width: DelveTokens.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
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
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              SymbolIcon(
                selected && enabled ? DelveIcons.radioOn : DelveIcons.radioOff,
                size: 20,
                color: !enabled
                    ? disabled
                    : selected
                    ? context.delve.signal
                    : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: context.text.bodyMedium!.copyWith(
                        color: enabled ? cs.onSurface : disabled,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: context.text.bodySmall!.copyWith(
                        color: enabled ? cs.onSurfaceVariant : disabled,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What went with a question, above its text: the screen's tag (28P-b) –
/// the miniature (or the text mark) and "‹app› · ‹site›".
class AssistScreenTag extends StatelessWidget {
  const AssistScreenTag({super.key, required this.label, this.jpeg});

  final String label;

  /// The screenshot that went; null: text only.
  final Uint8List? jpeg;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Row(
      key: const Key('assist.question.screen'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (jpeg case final bytes?)
          ScreenMiniature(jpeg: bytes, size: const Size(11, 25), radius: 3)
        else
          SymbolIcon(
            DelveIcons.notes,
            size: DelveTokens.iconSm,
            color: cs.onSurfaceVariant,
          ),
        const SizedBox(width: DelveTokens.space1),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
