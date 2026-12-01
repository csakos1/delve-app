import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n/app_localizations.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/widgets/page_scaffolds.dart';

/// What the pill's one accent disc shows: an empty field → the microphone,
/// text → Send, an empty field while a run is live → Stop.
enum AssistAction { mic, send, stop }

/// Where the opening (or closing) motion stands for the pill. [width] runs
/// 0 → 1 (64 dp → the full width), the others are opacities and the disc's
/// scale.
@immutable
class PillReveal {
  const PillReveal({
    required this.width,
    required this.background,
    required this.contents,
    required this.discScale,
    required this.discOpacity,
  });

  static const done = PillReveal(
    width: 1,
    background: 1,
    contents: 1,
    discScale: 1,
    discOpacity: 1,
  );

  final double width;
  final double background;
  final double contents;
  final double discScale;
  final double discOpacity;
}

/// The assistant's composer (28 Pill): “+” · the field · Thinking · the
/// action disc, 64 high, growing with the text to five lines. Its contents
/// are laid out at the final width from the first frame (a tap during the
/// opening lands where it will be); the opening only paints them inside
/// the pill's growing shape.
class AssistPill extends StatefulWidget {
  const AssistPill({
    super.key,
    required this.controller,
    required this.focus,
    required this.enabled,
    required this.hint,
    required this.thinking,
    required this.onThinking,
    required this.onAdd,
    required this.action,
    required this.onAction,
    this.reveal = PillReveal.done,
  });

  final TextEditingController controller;
  final FocusNode focus;

  /// False: no connection or not paired – the field takes no focus and the
  /// disc is inert.
  final bool enabled;
  final String hint;
  final bool thinking;
  final VoidCallback? onThinking;
  final VoidCallback? onAdd;
  final AssistAction action;
  final VoidCallback? onAction;
  final PillReveal reveal;

  @override
  State<AssistPill> createState() => _AssistPillState();
}

class _AssistPillState extends State<AssistPill> {
  /// Taller than one line: the corners are 28 instead of 32.
  bool _multiline = false;

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_changed);
  }

  @override
  void didUpdateWidget(AssistPill old) {
    super.didUpdateWidget(old);
    if (old.focus != widget.focus) {
      old.focus.removeListener(_changed);
      widget.focus.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.focus.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final r = widget.reveal;
    final radius = _multiline
        ? DelveAssistant.pillRadiusMultiline
        : DelveAssistant.pillRadius;

    final contents = Padding(
      padding: const EdgeInsets.all(DelveAssistant.pillPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _RoundButton(
            key: const Key('assist.add'),
            icon: DelveIcons.add,
            tooltip: l.assistAdd,
            filled: true,
            onPressed: widget.enabled ? widget.onAdd : null,
          ),
          const SizedBox(width: DelveTokens.space1),
          Expanded(
            child: TextField(
              key: const Key('assist.field'),
              controller: widget.controller,
              focusNode: widget.focus,
              enabled: widget.enabled,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              cursorColor: cs.primary,
              cursorWidth: 2,
              style: context.text.bodyLarge!.copyWith(
                fontSize: 16,
                height: 1.5,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                hintText: widget.hint,
                hintStyle: context.text.bodyLarge!.copyWith(
                  fontSize: 16,
                  height: 1.5,
                  color: d.textMuted,
                ),
              ),
            ),
          ),
          _RoundButton(
            key: const Key('assist.thinking'),
            icon: DelveIcons.thinking,
            tooltip: l.assistThinking,
            selected: widget.thinking,
            onPressed: widget.enabled ? widget.onThinking : null,
          ),
          const SizedBox(width: DelveTokens.space1),
          // the disc's place: the disc itself is drawn on top (it has a
          // motion of its own)
          const SizedBox(
            width: DelveAssistant.action,
            height: DelveAssistant.action,
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final full = box.maxWidth;
        final w = lerpDouble(
          DelveAssistant.pillHeight,
          full,
          r.width,
        )!.clamp(DelveAssistant.pillHeight, full + 8.0);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // the pill's body: right edge fixed, it opens leftwards
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: w,
              child: Opacity(
                opacity: r.background.clamp(0.0, 1.0),
                child: DecoratedBox(
                  key: const Key('assist.pill.body'),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: widget.focus.hasFocus
                          ? cs.outline
                          : cs.outlineVariant,
                      width: DelveTokens.hairline,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x73000000),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _Measured(
              onHeight: (h) {
                final multi = h > DelveAssistant.pillHeight + 0.5;
                if (multi != _multiline) setState(() => _multiline = multi);
              },
              child: _RevealClip(
                left: (full - w).clamp(0.0, full),
                radius: radius,
                child: Opacity(
                  opacity: r.contents.clamp(0.0, 1.0),
                  child: contents,
                ),
              ),
            ),
            Positioned(
              right: DelveAssistant.pillPadding,
              bottom: DelveAssistant.pillPadding,
              child: Opacity(
                opacity: r.discOpacity.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: r.discScale,
                  child: _ActionDisc(
                    action: widget.action,
                    enabled: widget.enabled,
                    onPressed: widget.onAction,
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

/// The one 48 dp accent disc: microphone, Send or Stop.
class _ActionDisc extends StatelessWidget {
  const _ActionDisc({
    required this.action,
    required this.enabled,
    required this.onPressed,
  });

  final AssistAction action;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final (icon, label, filled) = switch (action) {
      AssistAction.mic => (DelveIcons.mic, l.assistVoice, true),
      AssistAction.send => (DelveIcons.send, l.assistSend, false),
      AssistAction.stop => (DelveIcons.stop, l.assistStop, true),
    };
    final on = enabled && onPressed != null;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        key: Key('assist.action.${action.name}'),
        color: on ? cs.primary : cs.onSurface.withValues(alpha: 0.12),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: on ? onPressed : null,
          child: SizedBox(
            width: DelveAssistant.action,
            height: DelveAssistant.action,
            child: Center(
              child: AnimatedSwitcher(
                duration: DelveAssistant.micToSend,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.8, end: 1).animate(a),
                    child: child,
                  ),
                ),
                child: SymbolIcon(
                  icon,
                  key: ValueKey(action),
                  size: DelveAssistant.actionIcon,
                  filled: filled,
                  color: on ? cs.onPrimary : d.textDisabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// “+” (filled: a surface-3 disc) and the Thinking toggle (on: an
/// accent-container disc and the filled icon), 44 in a 48 target.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final on = onPressed != null;
    final Color bg;
    final Color fg;
    if (selected) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else {
      bg = filled ? cs.surfaceContainerHigh : Colors.transparent;
      fg = on ? cs.onSurfaceVariant : d.textDisabled;
    }
    return Semantics(
      button: true,
      toggled: filled ? null : selected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: DelveAssistant.pillButton,
          height: DelveAssistant.action,
          child: Center(
            child: Material(
              color: bg,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  width: selected ? 40 : DelveAssistant.pillButton,
                  height: selected ? 40 : DelveAssistant.pillButton,
                  child: Center(
                    child: SymbolIcon(
                      icon,
                      size: 22,
                      filled: selected,
                      color: fg,
                    ),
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

/// Paints its child only inside a rounded rectangle from [left] to the right
/// edge (the opening pill's shape); hit testing is not clipped, so the
/// controls work where they will be before the pill reaches them.
class _RevealClip extends SingleChildRenderObjectWidget {
  const _RevealClip({required this.left, required this.radius, super.child});

  final double left;
  final double radius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRevealClip(left, radius);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRevealClip renderObject,
  ) {
    renderObject
      ..left = left
      ..radius = radius;
  }
}

class _RenderRevealClip extends RenderProxyBox {
  _RenderRevealClip(this._left, this._radius);

  double _left;
  set left(double v) {
    if (v == _left) return;
    _left = v;
    markNeedsPaint();
  }

  double _radius;
  set radius(double v) {
    if (v == _radius) return;
    _radius = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_left <= 0.5) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    final clip = RRect.fromRectAndRadius(
      Rect.fromLTRB(_left, 0, size.width, size.height),
      Radius.circular(_radius),
    );
    layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      clip,
      super.paint,
      oldLayer: layer as ClipRRectLayer?,
    );
  }
}

/// Tells [onHeight] its child's height after a layout that changed it.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured renderObject) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (_last == h) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(h);
    });
  }
}
