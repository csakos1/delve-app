import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/layout.dart';
import '../../general/general_database.dart';
import '../../general/general_providers.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../chat/chat_items.dart';
import '../chat/composer.dart' show thinkingPillPadding;
import '../chat/markdown.dart';
import '../chat/message_press.dart';
import '../chat/streaming_text.dart';
import '../chat/thinking_block.dart';
import '../chat/usage.dart' show DashedRing, contextWarnPct;
import '../desktop/desktop_row.dart';
import '../desktop/layers.dart' show showDesktopPopover;
import '../format.dart';
import '../widgets/chat_row.dart' show ChatTile, generalSource;
import '../widgets/delve_sheet.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import 'general_format.dart';

// The General chat's own pieces (design 24). Everything else is the agent
// chat's (bubble, Markdown, thinking block, composer).

/// The model chip in the General chat's top bar: the context ring of the
/// last answer, the model's short name and ▾; warn colours above 75 %; a
/// dashed ring and “Pick a model” without a model. Opens the model picker;
/// a long press opens the chat's Usage sheet ([onLongPress]).
class ModelChip extends StatelessWidget {
  const ModelChip({
    super.key,
    required this.name,
    required this.pct,
    required this.onTap,
    this.onLongPress,
  });

  /// The short name; null: no usable model.
  final String? name;

  /// The context fill of the last answer (null before it).
  final double? pct;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  static const int maxChars = 14;

  static String clip(String name) =>
      name.length <= maxChars ? name : '${name.substring(0, maxChars - 1)}…';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final name = this.name;
    final pct = this.pct;
    final warn = pct != null && pct >= contextWarnPct;
    final percent = (pct ?? 0).round();

    final Color bg;
    final BorderSide side;
    final Color fg;
    final Widget lead;
    final String label;
    if (name == null) {
      bg = Colors.transparent;
      side = BorderSide(color: cs.outline);
      fg = cs.onSurfaceVariant;
      lead = CustomPaint(
        key: const Key('modelChip.empty'),
        size: const Size.square(18),
        painter: DashedRing(color: cs.outline, stroke: 2.5),
      );
      label = l.generalPickModel;
    } else if (warn) {
      bg = d.warnBg;
      side = BorderSide(color: d.warnBorder);
      fg = d.warnFg;
      lead = SymbolIcon(
        DelveIcons.warning,
        key: const Key('modelChip.warn'),
        size: DelveTokens.iconSm,
        filled: true,
        color: d.warnFg,
      );
      label = '${clip(name)} $percent%';
    } else {
      bg = cs.surfaceContainerHigh;
      side = BorderSide.none;
      fg = cs.onSurface;
      lead = SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(
          value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
          strokeWidth: 2.5,
          color: cs.onSurfaceVariant,
          backgroundColor: cs.surfaceContainerHighest,
        ),
      );
      label = clip(name);
    }
    final semantics = name == null
        ? l.generalPickModel
        : pct == null
        ? l.generalModelChipEmpty(name)
        : l.generalModelChipSemantics(name, percent);

    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: SizedBox(
        height: DelveTokens.touchTarget,
        child: Center(
          child: Material(
            color: bg,
            shape: StadiumBorder(side: side),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('general.modelChip'),
              onTap: onTap,
              onLongPress: onLongPress,
              child: SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      lead,
                      const SizedBox(width: 6),
                      Text(
                        label,
                        key: const Key('modelChip.label'),
                        maxLines: 1,
                        style: context.text.labelMedium!.copyWith(
                          color: fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 2),
                      SymbolIcon(
                        DelveIcons.expandMore,
                        size: 18,
                        color: warn ? fg : cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The General composer's Thinking pill – also the agent's when the model
/// always thinks. Only the word, no icon before it (Ákos, 12-05); h 32 in
/// a 48 dp target, the desktop 28 and its own target (as the agent's
/// pill: it sat 8 dp above the “+” there). ON: the selection (accent
/// container); OFF: outline. [locked] (the model always thinks):
/// primaryContainer with the lock after the word, not a switch – a tap
/// explains it. Long press – on the desktop a right click – picks the
/// effort ([onLongPress]).
class GeneralThinkingPill extends StatefulWidget {
  const GeneralThinkingPill({
    super.key,
    required this.on,
    required this.locked,
    required this.label,
    required this.lockedTip,
    this.onChanged,
    this.onLongPress,
  });

  final bool on;
  final bool locked;

  /// “Thinking” or “Thinking · High”.
  final String label;

  /// “GLM 5.3 always thinks”.
  final String lockedTip;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onLongPress;

  @override
  State<GeneralThinkingPill> createState() => _GeneralThinkingPillState();
}

class _GeneralThinkingPillState extends State<GeneralThinkingPill> {
  final _tip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final Color fg;
    final Color bg;
    final BorderSide side;
    if (widget.locked) {
      fg = cs.onPrimaryContainer;
      bg = cs.primaryContainer;
      side = BorderSide.none;
    } else if (widget.on) {
      fg = cs.onPrimaryContainer;
      bg = cs.primaryContainer;
      side = BorderSide.none;
    } else {
      fg = cs.onSurfaceVariant;
      bg = Colors.transparent;
      side = BorderSide(color: cs.outline);
    }
    final onChanged = widget.onChanged;
    final desktop = DesktopLayout.of(context);
    final pill = AnimatedContainer(
      duration: DelveTokens.short,
      curve: DelveTokens.shortCurve,
      height: desktop ? DelveDesktop.thinkingPill : 32,
      decoration: ShapeDecoration(
        color: bg,
        shape: StadiumBorder(side: side),
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('general.thinking'),
          onTap: widget.locked
              ? () => _tip.currentState?.ensureTooltipVisible()
              : onChanged == null
              ? null
              : () => onChanged(!widget.on),
          onLongPress: widget.onLongPress,
          // the desktop's way to the effort: a right click (L2d3)
          onSecondaryTap: widget.onLongPress,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: thinkingPillPadding(desktop: desktop),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  key: const Key('general.thinking.label'),
                  style: context.text.labelLarge!.copyWith(color: fg),
                ),
                if (widget.locked) ...[
                  const SizedBox(width: DelveTokens.space1),
                  SymbolIcon(
                    DelveIcons.lock,
                    key: const Key('general.thinking.lock'),
                    size: 14,
                    color: fg,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      toggled: widget.locked ? null : widget.on,
      label: widget.locked ? widget.lockedTip : widget.label,
      hint: widget.onLongPress == null ? null : l.generalEffortHint,
      excludeSemantics: true,
      child: SizedBox(
        height: desktop ? DelveDesktop.thinkingPill : DelveTokens.touchTarget,
        child: Center(
          child: widget.locked
              ? Tooltip(
                  key: _tip,
                  message: widget.lockedTip,
                  // above the pill: below it is the keyboard, which hid
                  // the text (phone, 2026-11)
                  preferBelow: false,
                  triggerMode: TooltipTriggerMode.manual,
                  child: pill,
                )
              : pill,
        ),
      ),
    );
  }
}

/// What the effort sheet returns: the chosen effort, null for the model's
/// default.
typedef EffortChoice = ({String? effort});

/// The thinking effort of the next message: the model's default or one of
/// its efforts (strongest first). Null: dismissed. In the desktop layout a
/// popover under (or over) [anchor] – the Thinking pill (L2d3).
Future<EffortChoice?> showEffortSheet(
  BuildContext context, {
  required String model,
  required List<String> efforts,
  required String? defaultEffort,
  required String? current,
  BuildContext? anchor,
}) {
  if (anchor != null && DesktopLayout.of(context)) {
    return showDesktopPopover<EffortChoice>(
      anchor,
      size: Size(
        DelveDesktop.effortWidth,
        DelveDesktop.effortHead + DelveDesktop.effortRow * (efforts.length + 1),
      ),
      builder: (_) => _EffortList(
        model: model,
        efforts: efforts,
        defaultEffort: defaultEffort,
        current: current,
        embedded: true,
      ),
    );
  }
  return showDelveSheet<EffortChoice>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.colors.surfaceContainerHigh,
    builder: (_) => SafeArea(
      child: _EffortList(
        model: model,
        efforts: efforts,
        defaultEffort: defaultEffort,
        current: current,
      ),
    ),
  );
}

/// The efforts as rows, the chosen one tinted and checked. [embedded]: in
/// the desktop's popover – its own top padding, rows 36.
class _EffortList extends StatelessWidget {
  const _EffortList({
    required this.model,
    required this.efforts,
    required this.defaultEffort,
    required this.current,
    this.embedded = false,
  });

  final String model;
  final List<String> efforts;
  final String? defaultEffort;
  final String? current;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final selected = current != null && efforts.contains(current)
        ? current
        : null;
    final byDefault = defaultEffort;
    Widget row(String? effort, String label) {
      final on = effort == selected;
      return ListTile(
        key: Key('effort.${effort ?? 'default'}'),
        minTileHeight: embedded ? DelveDesktop.effortRow : null,
        tileColor: on ? cs.primaryContainer : null,
        title: Text(
          label,
          style: (embedded ? context.text.bodyMedium! : context.text.bodyLarge!)
              .copyWith(color: on ? cs.onPrimaryContainer : null),
        ),
        trailing: on
            ? SymbolIcon(
                DelveIcons.check,
                size: embedded ? 18 : 22,
                color: cs.onPrimaryContainer,
              )
            : null,
        onTap: () => Navigator.of(context).pop((effort: effort)),
      );
    }

    final side = embedded ? DelveTokens.space3 : DelveTokens.space6;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              side,
              embedded ? DelveTokens.space3 : 0,
              side,
              embedded ? DelveTokens.space2 : DelveTokens.space3,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.generalEffortTitle,
                  style: embedded
                      ? context.text.titleSmall
                      : context.text.titleLarge,
                ),
                Text(
                  l.generalEffortSub(model),
                  maxLines: embedded ? 1 : null,
                  overflow: embedded ? TextOverflow.ellipsis : null,
                  style: context.text.labelMedium!.copyWith(
                    color: context.delve.textMuted,
                  ),
                ),
              ],
            ),
          ),
          row(
            null,
            byDefault == null
                ? l.generalEffortDefaultPlain
                : l.generalEffortDefault(effortLabel(l, byDefault)),
          ),
          for (final e in efforts) row(e, effortLabel(l, e)),
          const SizedBox(height: DelveTokens.space2),
        ],
      ),
    );
  }
}

/// “Switched to GLM 5.3 · 21:12”, centred between two hairlines.
class SwitchMarker extends StatelessWidget {
  const SwitchMarker({super.key, required this.model, required this.at});

  final String model;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = context.delve.textMuted;
    Widget rule() => Expanded(
      child: Container(height: DelveTokens.hairline, color: cs.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space1),
      child: Row(
        children: [
          rule(),
          const SizedBox(width: DelveTokens.space3),
          SymbolIcon(DelveIcons.modelSwitch, size: 14, color: muted),
          const SizedBox(width: DelveTokens.space1),
          Text(
            l.generalSwitched(model, clockTime(at, DateTime.now())),
            key: const Key('general.switch'),
            style: context.text.labelSmall!.copyWith(color: muted),
          ),
          const SizedBox(width: DelveTokens.space3),
          rule(),
        ],
      ),
    );
  }
}

/// A user message: its images (tiles, right-aligned) above the bubble.
class GeneralUserMessage extends StatelessWidget {
  const GeneralUserMessage({
    super.key,
    required this.text,
    required this.images,
    required this.onOpenImage,
  });

  final String text;
  final List<GeneralImageRef> images;
  final void Function(GeneralImageRef) onOpenImage;

  @override
  Widget build(BuildContext context) {
    final tile = images.length == 1 ? 200.0 : 112.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (images.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(
              bottom: text.isEmpty ? 0 : DelveTokens.space2,
            ),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: DelveTokens.space2,
              runSpacing: DelveTokens.space2,
              children: [
                for (final (i, img) in images.indexed)
                  GeneralImageTile(
                    key: ValueKey('general.img.${img.id}'),
                    image: img,
                    index: i + 1,
                    size: tile,
                    onTap: () => onOpenImage(img),
                  ),
              ],
            ),
          ),
        if (text.isNotEmpty) UserBubble(text: text),
      ],
    );
  }
}

/// One image of a General message, from the phone's database.
class GeneralImageTile extends ConsumerWidget {
  const GeneralImageTile({
    super.key,
    required this.image,
    required this.index,
    required this.size,
    this.onTap,
  });

  final GeneralImageRef image;
  final int index;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final bytes = ref.watch(generalImageBytesProvider(image.id));
    final body = switch (bytes) {
      AsyncData(:final value) => Image.memory(
        value,
        fit: BoxFit.cover,
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _broken(context),
      ),
      AsyncError() => _broken(context),
      _ => const SizedBox.shrink(),
    };
    return Semantics(
      image: true,
      button: onTap != null,
      label: l.generalImage(index),
      child: Material(
        color: cs.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DelveTokens.rmd),
          side: BorderSide(
            color: cs.outlineVariant,
            width: DelveTokens.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: size, child: body),
        ),
      ),
    );
  }

  Widget _broken(BuildContext context) => Center(
    child: SymbolIcon(
      DelveIcons.imageGone,
      size: 22,
      color: context.delve.textMuted,
    ),
  );
}

/// A General image full screen (pinch to zoom).
class GeneralImageViewer extends ConsumerWidget {
  const GeneralImageViewer({super.key, required this.image});

  final GeneralImageRef image;

  static Future<void> open(BuildContext context, GeneralImageRef image) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => GeneralImageViewer(image: image),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(generalImageBytesProvider(image.id));
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor: context.colors.surfaceContainer,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: const SymbolIcon(DelveIcons.close),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(byteSize(image.size), style: context.text.titleMedium),
      ),
      body: Center(
        child: switch (bytes) {
          AsyncData(:final value) => InteractiveViewer(
            maxScale: 6,
            child: Image.memory(value, gaplessPlayback: true),
          ),
          AsyncError() => SymbolIcon(
            DelveIcons.imageGone,
            color: context.delve.textMuted,
          ),
          _ => const CircularProgressIndicator(),
        },
      ),
    );
  }
}

/// What a failed answer offers (the screen does it).
enum GeneralErrorAction { openSettings, retry, pickModel }

/// A failed General answer: role colours, icon, title, the reason with the
/// HTTP code, and its actions (design 24, error banners). 429 counts down
/// before Retry.
class GeneralErrorBanner extends StatelessWidget {
  const GeneralErrorBanner({
    super.key,
    required this.code,
    required this.message,
    required this.failedAt,
    required this.onAction,
    this.retryAfterS,
  });

  final String? code;
  final String? message;
  final int? retryAfterS;

  /// When the answer failed (the 429 countdown starts there).
  final DateTime failedAt;
  final void Function(GeneralErrorAction) onAction;

  static int? httpStatus(String? code) => switch (code) {
    'unauthorized' => 401,
    'key_limit' => 402,
    'no_provider' => 404,
    'bad_request' => 400,
    'rate_limited' => 429,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (kind, icon, title, actions) = switch (code) {
      'unauthorized' => (
        StatusKind.alert,
        DelveIcons.keyOff,
        l.generalErrKey,
        const [GeneralErrorAction.openSettings],
      ),
      'key_limit' => (
        StatusKind.alert,
        DelveIcons.wallet,
        l.generalErrLimit,
        const [GeneralErrorAction.openSettings, GeneralErrorAction.retry],
      ),
      'no_provider' => (
        StatusKind.alert,
        DelveIcons.shield,
        l.generalErrNoProvider,
        const [GeneralErrorAction.pickModel],
      ),
      'rate_limited' => (
        StatusKind.warn,
        DelveIcons.hourglass,
        l.generalErrRateNow,
        const [GeneralErrorAction.retry],
      ),
      'network' => (
        StatusKind.alert,
        DelveIcons.offline,
        l.generalErrNetwork,
        const [GeneralErrorAction.retry],
      ),
      'bad_request' => (
        StatusKind.alert,
        DelveIcons.error,
        l.generalErrBadRequest,
        const [GeneralErrorAction.retry, GeneralErrorAction.pickModel],
      ),
      'upstream' => (
        StatusKind.alert,
        DelveIcons.error,
        l.generalErrUpstream,
        const [GeneralErrorAction.retry],
      ),
      _ => (
        StatusKind.alert,
        DelveIcons.error,
        l.generalErrUnknown,
        const [GeneralErrorAction.retry],
      ),
    };
    final status = httpStatus(code);
    final msg = message;
    final reason = [
      if (msg != null && msg.isNotEmpty) msg,
      if (status != null) 'HTTP $status',
    ].join(' · ');
    final wait = code == 'rate_limited' ? retryAfterS : null;
    if (wait != null && wait > 0) {
      return _Countdown(
        until: failedAt.add(Duration(seconds: wait)),
        total: wait,
        builder: (left) => _body(
          context,
          kind: kind,
          lead: left > 0
              ? _ring(context, left / wait)
              : _icon(context, kind, icon),
          title: left > 0 ? l.generalErrRate(left) : title,
          reason: reason,
          actions: actions,
          enabled: left <= 0,
        ),
      );
    }
    return _body(
      context,
      kind: kind,
      lead: _icon(context, kind, icon),
      title: title,
      reason: reason,
      actions: actions,
      enabled: true,
    );
  }

  Widget _icon(BuildContext context, StatusKind kind, IconData icon) =>
      SymbolIcon(
        icon,
        size: DelveTokens.iconMd,
        filled: true,
        color: context.status(kind).fg,
      );

  Widget _ring(BuildContext context, double left) => SizedBox.square(
    key: const Key('general.error.countdown'),
    dimension: DelveTokens.iconMd,
    child: CircularProgressIndicator(
      value: left.clamp(0.0, 1.0),
      strokeWidth: 2.5,
      color: context.delve.warnFg,
      backgroundColor: context.delve.warnBorder,
    ),
  );

  Widget _body(
    BuildContext context, {
    required StatusKind kind,
    required Widget lead,
    required String title,
    required String reason,
    required List<GeneralErrorAction> actions,
    required bool enabled,
  }) {
    final l = AppLocalizations.of(context);
    final c = context.status(kind);
    String label(GeneralErrorAction a) => switch (a) {
      GeneralErrorAction.openSettings => l.generalOpenSettings,
      GeneralErrorAction.retry => l.retry,
      GeneralErrorAction.pickModel => l.generalPickAnother,
    };
    return Container(
      key: Key('general.error.${code ?? 'unknown'}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.border, width: DelveTokens.hairline),
        borderRadius: BorderRadius.circular(DelveTokens.rmd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 1), child: lead),
              const SizedBox(width: DelveTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      key: const Key('general.error.title'),
                      style: context.text.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (reason.isNotEmpty)
                      Text(
                        reason,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall!.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              children: [
                for (final a in actions)
                  TextButton(
                    key: Key('general.error.${a.name}'),
                    onPressed: a == GeneralErrorAction.retry && !enabled
                        ? null
                        : () => onAction(a),
                    style: TextButton.styleFrom(
                      foregroundColor: c.fg,
                      minimumSize: const Size(0, 36),
                    ),
                    child: Text(label(a)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Seconds left until [until], ticking.
class _Countdown extends StatefulWidget {
  const _Countdown({
    required this.until,
    required this.total,
    required this.builder,
  });

  final DateTime until;
  final int total;
  final Widget Function(int left) builder;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _timer;

  int get _left {
    final ms = widget.until.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  @override
  void initState() {
    super.initState();
    if (_left > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() {});
        if (_left <= 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_left);
}

/// One answer: the thought row, Markdown full width (no bubble, no rail),
/// then the footer: done (model · cost · tokens, copy), writing (signal
/// dot, clock), stopped. A failed answer shows the error banner after what
/// arrived. A long press lifts the text and opens its menu (H2b,
/// [MessagePress]).
class GeneralAnswer extends StatelessWidget {
  const GeneralAnswer({
    super.key,
    required this.message,
    required this.modelName,
    required this.showTokens,
    required this.onErrorAction,
  });

  final GeneralMessageRow message;
  final String modelName;
  final bool showTokens;
  final void Function(GeneralErrorAction) onErrorAction;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final streaming = m.status == 'streaming';
    final failed = m.status == 'failed';
    final reasoning = m.reasoning?.trim() ?? '';
    final text = m.content;
    final thinkingNow =
        streaming && text.trim().isEmpty && reasoning.isNotEmpty;
    return Column(
      key: ValueKey('general.answer.${m.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reasoning.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: DelveTokens.space2),
            child: ThinkingBlock(
              key: ValueKey('thinking.${m.id}'),
              live: thinkingNow,
              since: m.createdAt,
              reasoning: thinkingNow ? null : m.reasoning,
            ),
          ),
        if (text.trim().isNotEmpty)
          // H2b (M2): a long press lifts the answer, its menu docks
          MessagePress(
            source: text,
            // H2b: an answer that streams comes in evenly, with a caret
            child: streaming
                ? StreamingText(key: ValueKey('stream.${m.id}'), data: text)
                : DelveMarkdown(data: text),
          ),
        if (failed)
          Padding(
            padding: EdgeInsets.only(
              top: text.trim().isEmpty ? 0 : DelveTokens.space2,
            ),
            child: GeneralErrorBanner(
              code: m.errorCode,
              message: m.errorMessage,
              retryAfterS: m.retryAfterS,
              failedAt: m.createdAt,
              onAction: onErrorAction,
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: DelveTokens.space1),
            child: streaming
                ? _WritingFooter(model: modelName, since: m.createdAt)
                : _footer(context),
          ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final m = message;
    final stopped = m.status == 'stopped';
    final cost = m.costUsd;
    final parts = [
      if (stopped) l.generalStopped,
      modelName,
      if (cost != null && cost >= kCostHiddenBelow) usdText(cost),
      if (showTokens && m.tokensOut != null)
        l.generalTokens(tokenCount(m.tokensOut!)),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 24),
      child: Row(
        children: [
          if (stopped) ...[
            SymbolIcon(
              DelveIcons.stopped,
              key: const Key('general.footer.stopped'),
              size: 14,
              filled: true,
              color: d.infoFg,
            ),
            const SizedBox(width: DelveTokens.space1),
          ],
          Flexible(
            child: Text(
              parts.join(' · '),
              key: const Key('general.footer'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall!.copyWith(color: d.textMuted),
            ),
          ),
          if (m.content.trim().isNotEmpty)
            SizedBox(
              width: 36,
              height: 32,
              child: IconButton(
                key: const Key('general.footer.copy'),
                tooltip: l.copy,
                padding: EdgeInsets.zero,
                iconSize: 16,
                onPressed: () => copyWithNote(context, m.content),
                icon: SymbolIcon(DelveIcons.copy, size: 16, color: d.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}

/// “GLM 5.3 · writing · 0:09” with the 6 dp signal dot; ticks every second.
class _WritingFooter extends StatefulWidget {
  const _WritingFooter({required this.model, required this.since});

  final String model;
  final DateTime since;

  @override
  State<_WritingFooter> createState() => _WritingFooterState();
}

class _WritingFooterState extends State<_WritingFooter> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = context.delve.signal;
    final clock = countdownText(DateTime.now().difference(widget.since));
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '${widget.model} · ${l.generalWriting} · $clock',
              key: const Key('general.footer.writing'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall!.copyWith(color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

/// A General chat in the Chats list: on the phone a quiet [ChatTile] (R6)
/// with the context level and number of its last answer, then the marker
/// (`cloud` + “General · GLM 5.3” in info) and the chat's cost in muted
/// mono; on the desktop the list column's row.
class GeneralListRow extends StatelessWidget {
  const GeneralListRow({
    super.key,
    required this.chat,
    required this.modelName,
    required this.onTap,
    this.background,
    this.selected = false,
    this.onArchive,
    this.onUnarchive,
    this.onDelete,
    this.source = false,
  });

  final GeneralChatRow chat;
  final String modelName;
  final VoidCallback onTap;

  /// The phone's lists (H5b-1): the row is the chat's [ContainerSource]
  /// ([generalSource]).
  final bool source;

  /// The desktop list column (L2b): the open chat's row.
  final bool selected;

  /// The desktop's hover action and menu entry; null: none.
  final VoidCallback? onArchive;

  /// The desktop's archive filter (L2b2): Unarchive and Delete on hover and
  /// in the menu.
  final VoidCallback? onUnarchive;
  final VoidCallback? onDelete;

  /// The row's surface (the desktop's list column and its selected row);
  /// null: the page colour.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final title = chat.title?.trim();
    if (DesktopLayout.of(context)) {
      return _desktop(context, l, d, title);
    }
    // R6 (round 14): a quiet row with the context level and number too
    // (Ákos, 12-05); General chats are never under Now
    final pct = generalContextPct(chat);
    return ChatTile(
      title: title == null || title.isEmpty ? l.newChat : title,
      time: listTime(chat.updatedAt, DateTime.now()),
      pct: pct,
      warn: pct != null && pct >= contextWarnPct,
      meta: Row(
        key: const Key('chats.marker.general'),
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(DelveIcons.cloud, size: 14, color: d.infoFg),
          const SizedBox(width: DelveTokens.space1),
          Flexible(
            child: Text(
              l.generalMarker(modelName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall!.copyWith(color: d.infoFg),
            ),
          ),
          if (chat.costUsd >= kCostHiddenBelow)
            Text(
              ' · ${usdText(chat.costUsd)}',
              key: const Key('chats.cost'),
              style: DelveText.monoSmall.copyWith(color: d.textMuted),
            ),
        ],
      ),
      source: source ? generalSource(chat.id) : null,
      onTap: onTap,
    );
  }

  Widget _desktop(
    BuildContext context,
    AppLocalizations l,
    DelveColors d,
    String? title,
  ) {
    final archive = onArchive;
    final unarchive = onUnarchive;
    final delete = onDelete;
    return DesktopRowFrame(
      key: const Key('chats.row.general'),
      selected: selected,
      onTap: onTap,
      moreTooltip: l.desktopRowMore,
      actions: [
        if (archive != null)
          DesktopRowAction(
            key: const Key('chats.row.archive'),
            icon: DelveIcons.archive,
            tooltip: l.chatsArchive,
            onPressed: archive,
          ),
        if (unarchive != null)
          DesktopRowAction(
            key: const Key('chats.row.unarchive'),
            icon: DelveIcons.unarchive,
            tooltip: l.archivedRestore,
            onPressed: unarchive,
          ),
        if (delete != null)
          DesktopRowAction(
            key: const Key('chats.row.delete'),
            icon: DelveIcons.delete,
            tooltip: l.generalMenuDelete,
            onPressed: delete,
          ),
      ],
      menu: [
        DesktopMenuItem(
          icon: DelveIcons.openLink,
          label: l.desktopRowOpen,
          onSelected: onTap,
        ),
        if (archive != null)
          DesktopMenuItem(
            icon: DelveIcons.archive,
            label: l.chatsArchive,
            onSelected: archive,
          ),
        if (unarchive != null)
          DesktopMenuItem(
            icon: DelveIcons.unarchive,
            label: l.archivedRestore,
            onSelected: unarchive,
          ),
        if (delete != null)
          DesktopMenuItem(
            key: const Key('chats.menu.delete'),
            icon: DelveIcons.delete,
            label: l.generalMenuDelete,
            onSelected: delete,
            destructive: true,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title == null || title.isEmpty ? l.newChat : title,
                  key: const Key('chats.title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DelveDesktopText.rowTitle.copyWith(
                    color: context.colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                listTime(chat.updatedAt, DateTime.now()),
                key: const Key('chats.time'),
                style: DelveDesktopText.meta.copyWith(color: d.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            key: const Key('chats.marker.general'),
            children: [
              SymbolIcon(DelveIcons.cloud, size: 13, color: d.infoFg),
              const SizedBox(width: DelveTokens.space1),
              Flexible(
                child: Text(
                  l.generalMarker(modelName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DelveDesktopText.meta.copyWith(color: d.infoFg),
                ),
              ),
              if (chat.costUsd >= kCostHiddenBelow)
                Text(
                  ' · ${usdText(chat.costUsd)}',
                  key: const Key('chats.cost'),
                  style: DelveText.monoSmall.copyWith(color: d.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Which chats the Chats list shows; [projects] (the phone, PR2a): the
/// projects in place of the chats.
enum ChatsFilter { all, agent, general, projects }

ChatsFilter chatsFilterOf(String? raw) => ChatsFilter.values.firstWhere(
  (f) => f.name == raw,
  orElse: () => ChatsFilter.all,
);

/// The stored filter as far as this list has it: [general] – a General key
/// is saved, [projects] – the Projects segment is there (the phone, with a
/// server that has projects). What it has no control for shows all chats.
ChatsFilter chatsFilterShown(
  ChatsFilter stored, {
  required bool general,
  required bool projects,
}) => switch (stored) {
  ChatsFilter.all => ChatsFilter.all,
  ChatsFilter.agent => general || projects ? stored : ChatsFilter.all,
  ChatsFilter.general => general ? stored : ChatsFilter.all,
  ChatsFilter.projects => projects ? stored : ChatsFilter.all,
};

/// All · Agent · General under the Chats header (once a key is saved).
class ChatsFilterChips extends StatelessWidget {
  const ChatsFilterChips({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ChatsFilter value;
  final ValueChanged<ChatsFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // the desktop (L2b2): 26 px chips in a 38 px row
    final desktop = DesktopLayout.of(context);
    return SizedBox(
      height: desktop ? 38 : 48,
      child: ListView(
        key: const Key('chats.filters'),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 12 : DelveTokens.space4,
        ),
        children: [
          for (final (f, icon, label) in [
            (ChatsFilter.all, null, l.chatsFilterAll),
            (ChatsFilter.agent, DelveIcons.computer, l.chatsFilterAgent),
            (ChatsFilter.general, DelveIcons.cloud, l.chatsFilterGeneral),
          ]) ...[
            if (f != ChatsFilter.all) const SizedBox(width: DelveTokens.space2),
            Center(
              child: DelveFilterChip(
                key: Key('chats.filter.${f.name}'),
                selected: value == f,
                icon: icon,
                label: label,
                semantics: l.chatsFilterLabel(label),
                onTap: () => onChanged(f),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A filter chip (design 02a / 24): h 32, radius 8; on = primaryContainer
/// fill, no check – a chip with an icon fills it (FILL 1), as the Chats
/// kind switch does. Also the News page's chips (26) and the Timeline's.
///
/// [emphasis] (J5b-3, N1140): the row draws one fill behind its chips that
/// swims from chip to chip – this chip draws none of its own; its outline
/// fades and its colours turn by how much of the fill is on it (0 – 1).
/// [selected] still says what is chosen (semantics).
///
/// [height]: the chip's own (the desktop's Notes chips are 28, J7a); null:
/// 32, on the desktop 26.
class DelveFilterChip extends StatelessWidget {
  const DelveFilterChip({
    super.key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.dot,
    this.emphasis,
    this.height,
  });

  final bool selected;
  final IconData? icon;
  final String label;
  final String semantics;
  final VoidCallback onTap;

  /// An 8 dp dot before the label (a News topic's colour, 26 D3), on or
  /// off.
  final Color? dot;

  /// How much of the row's shared fill is on it; null: it draws its own.
  final double? emphasis;

  final double? height;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final shared = emphasis != null;
    final on = (emphasis ?? (selected ? 1.0 : 0.0)).clamp(0.0, 1.0);
    final fg = shared
        ? Color.lerp(cs.onSurfaceVariant, cs.onPrimaryContainer, on)!
        : (selected ? cs.onPrimaryContainer : cs.onSurfaceVariant);
    final text = shared
        ? Color.lerp(cs.onSurface, cs.onPrimaryContainer, on)!
        : (selected ? fg : cs.onSurface);
    final lead = icon;
    final dotColor = lead == null ? dot : null;
    // the desktop (design 27 “Density”): 26 high, padding 0 / 10
    final desktop = DesktopLayout.of(context);
    final side = desktop ? 10.0 : DelveTokens.space4;
    return Semantics(
      selected: selected,
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: selected && !shared ? cs.primaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DelveTokens.rsm),
          side: shared
              ? BorderSide(
                  color: cs.outlineVariant.withValues(
                    alpha: cs.outlineVariant.a * (1 - on),
                  ),
                )
              : selected
              ? BorderSide.none
              : BorderSide(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            context.haptic(HapticRecipe.segment);
            onTap();
          },
          child: SizedBox(
            height: height ?? (desktop ? 26 : 32),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                lead == null && dotColor == null
                    ? side
                    : (desktop ? 6 : DelveTokens.space2) +
                          (dotColor != null ? 4 : 0),
                0,
                side,
                0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (lead != null) ...[
                    SymbolIcon(
                      lead,
                      size: desktop ? 15 : 18,
                      filled: shared ? on >= 0.5 : selected,
                      color: fg,
                    ),
                    SizedBox(width: desktop ? 6 : DelveTokens.space2),
                  ] else if (dotColor != null) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style:
                        (desktop
                                ? DelveDesktopText.control
                                : context.text.labelLarge!)
                            .copyWith(color: text),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The kind of a new chat.
enum ChatKind { agent, general }

/// The remembered kind (Agent when nothing was chosen yet).
ChatKind chatKindOf(String? raw) =>
    raw == ChatKind.general.name ? ChatKind.general : ChatKind.agent;

/// New chat: Agent / General, a 2-segment control under the top bar.
class ChatKindSwitch extends StatelessWidget {
  const ChatKindSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ChatKind value;
  final ValueChanged<ChatKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    if (DesktopLayout.of(context)) return _desktop(context, l, cs);
    Widget segment(ChatKind kind, IconData icon, String title, String sub) {
      final on = value == kind;
      final fg = on ? cs.onPrimaryContainer : cs.onSurface;
      final subFg = on ? cs.onPrimaryContainer : cs.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          label: title,
          child: Material(
            color: on ? cs.primaryContainer : Colors.transparent,
            child: InkWell(
              key: Key('newChat.kind.${kind.name}'),
              onTap: () {
                context.haptic(HapticRecipe.segment);
                onChanged(kind);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Padding(
                  padding: const EdgeInsets.all(DelveTokens.space3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SymbolIcon(
                        icon,
                        size: DelveTokens.iconMd,
                        filled: on,
                        color: fg,
                      ),
                      const SizedBox(width: DelveTokens.space2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: context.text.labelLarge!.copyWith(
                                color: fg,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              sub,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelSmall!.copyWith(
                                color: subFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space4,
        DelveTokens.space3,
        DelveTokens.space4,
        0,
      ),
      // the outline is drawn over the segments: under them, the selected
      // one's fill covered it in the corners (phone, 2026-11)
      child: Container(
        key: const Key('newChat.kind'),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: cs.outline, width: DelveTokens.hairline),
          borderRadius: BorderRadius.circular(DelveTokens.rlg),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DelveTokens.rlg),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                segment(
                  ChatKind.agent,
                  DelveIcons.computer,
                  l.newChatAgent,
                  l.newChatAgentSub,
                ),
                Container(width: DelveTokens.hairline, color: cs.outline),
                segment(
                  ChatKind.general,
                  DelveIcons.cloud,
                  l.newChatGeneral,
                  l.newChatGeneralSub,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The desktop's choice (27W-2h): two 260 px cells side by side, the
  /// selected one `accent-container`, radius 10.
  Widget _desktop(BuildContext context, AppLocalizations l, ColorScheme cs) {
    Widget cell(ChatKind kind, IconData icon, String title, String sub) {
      final on = value == kind;
      final fg = on ? cs.onPrimaryContainer : cs.onSurface;
      final subFg = on ? cs.onPrimaryContainer : cs.onSurfaceVariant;
      return Semantics(
        selected: on,
        button: true,
        label: title,
        child: SizedBox(
          width: 260,
          child: Material(
            color: on ? cs.primaryContainer : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: on ? BorderSide.none : BorderSide(color: cs.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('newChat.kind.${kind.name}'),
              onTap: () {
                context.haptic(HapticRecipe.segment);
                onChanged(kind);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SymbolIcon(icon, size: 18, filled: on, color: fg),
                    const SizedBox(width: DelveTokens.space2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: DelveDesktopText.rowTitle.copyWith(
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: DelveDesktopText.rowSecondary.copyWith(
                              color: subFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      key: const Key('newChat.kind'),
      padding: const EdgeInsets.only(top: DelveTokens.space4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: cell(
              ChatKind.agent,
              DelveIcons.computer,
              l.newChatAgent,
              l.newChatAgentSub,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: cell(
              ChatKind.general,
              DelveIcons.cloud,
              l.newChatGeneral,
              l.newChatGeneralSub,
            ),
          ),
        ],
      ),
    );
  }
}
