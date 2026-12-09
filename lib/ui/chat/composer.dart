import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/layout.dart';
import '../../app/platform.dart';
import '../../attachments/composer_attachments.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/pane_focus.dart' show PaneEntry;
import '../desktop/panes.dart' show ReadingColumn;
import '../widgets/page_scaffolds.dart';
import 'attachments.dart';
import 'send_flight.dart';

/// The floating composer: a surface-1 container (radius 24, elevation-1) with
/// the attachment chips and the message field on top and a row of [+], the
/// Thinking pill and Send / Stop below. Send shows whenever there is text or
/// an uploaded attachment (a message typed during a run is queued);
/// otherwise Stop while a run is active.
///
/// The phone (Ákos, 12-05, the Claude app's composer as the reference): “+”
/// and Send / Stop are 36 dp circles in 48 dp targets, 10 dp in from the
/// box's inner edge as before; the pill 8 dp after the “+”, its centre on
/// the circles' line; the text 17 / 24.
///
/// H2b (M3): Send plays `send` and the text travels to its bubble
/// ([SendFlight]); Stop presses in to 0.88 and comes back, with `stop`.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.onSend,
    this.onStop,
    this.queued = 0,
    this.leading = const [],
    this.caption,
    this.attachments,
    this.onAdd,
    this.attachmentsAllowed = true,
    this.controller,
    this.focusNode,
    this.hintText,
    this.sendBlocked = false,
    this.onPaste,
    this.autofocus = false,
  });

  /// The field's placeholder (General: “Message GLM 5.3…”); null: the
  /// agent's.
  final String? hintText;

  /// Nothing can be sent now (General: an answer is streaming, or a
  /// provider warning waits); Stop still shows while [onStop] is set.
  final bool sendBlocked;

  /// Returns once the message is queued; the field clears then (the caller
  /// clears [attachments]).
  final Future<void> Function(String text) onSend;

  /// The photos and files of the next message; null: none can be added.
  final ComposerAttachments? attachments;

  /// "+": asks where the next attachment comes from; null disables it.
  final VoidCallback? onAdd;

  /// Attachments are only sent over a live connection (decision 334).
  final bool attachmentsAllowed;

  /// Non-null while a run of this chat is active.
  final VoidCallback? onStop;

  /// Queued runs of this chat ("N more messages queued").
  final int queued;

  /// Controls after [+] (the Thinking pill).
  final List<Widget> leading;

  /// A short note under the row ("Applies to your next message"); fades.
  final String? caption;

  /// The message field's text, when the caller fills it (a shared link);
  /// otherwise the composer keeps its own.
  final TextEditingController? controller;

  /// The field's focus, when the caller moves it there (a quote, H2b);
  /// otherwise the composer keeps its own.
  final FocusNode? focusNode;

  /// The desktop's Ctrl+V in the field: true when it attached what the
  /// clipboard holds (an image, files); otherwise the field pastes the text.
  final Future<bool> Function()? onPaste;

  /// The field takes the focus when the composer appears (the desktop's new
  /// chat, Ctrl+N).
  final bool autofocus;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> with TickerProviderStateMixin {
  TextEditingController? _own;
  FocusNode? _ownFocus;
  bool _sending = false;

  /// The message field and its text style (where a sent message leaves).
  final _field = GlobalKey();
  TextStyle? _fieldStyle;

  TextEditingController get _controller => widget.controller ?? _own!;
  FocusNode get _focus => widget.focusNode ?? _ownFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _own = TextEditingController();
    if (widget.focusNode == null) {
      _ownFocus = FocusNode(debugLabel: 'composer');
    }
    _controller.addListener(_changed);
    widget.attachments?.addListener(_changed);
    // Enter from the desktop's list comes here (L2d2)
    PaneEntry.register(this, _focus);
    // a requested focus, not `autofocus`: the desktop shell holds the focus
    // already, and autofocus only takes an empty scope
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachments != widget.attachments) {
      oldWidget.attachments?.removeListener(_changed);
      widget.attachments?.addListener(_changed);
    }
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _own)?.removeListener(_changed);
      if (widget.controller == null) {
        _own ??= TextEditingController();
      } else {
        _own?.dispose();
        _own = null;
      }
      _controller.addListener(_changed);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      if (widget.focusNode == null) {
        _ownFocus ??= FocusNode(debugLabel: 'composer');
      }
      PaneEntry.register(this, _focus);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SendFlight.cancel(this);
    PaneEntry.unregister(this);
    widget.attachments?.removeListener(_changed);
    widget.controller?.removeListener(_changed);
    _own?.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  /// Text or uploaded attachments, nothing still uploading or failed, and
  /// attachments only while connected.
  bool get _canSend {
    final a = widget.attachments;
    final hasText = _controller.text.trim().isNotEmpty;
    if (a == null || a.isEmpty) return hasText;
    return !a.busy && !a.hasFailed && widget.attachmentsAllowed;
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (!_canSend || _sending) return;
    // H2b: a click as the finger lifts, and the words leave for the bubble
    context.haptic(HapticRecipe.send);
    final field = _field.currentContext;
    final style = _fieldStyle;
    if (field != null && style != null) {
      SendFlight.takeOff(field: field, text: text, style: style, vsync: this);
    }
    setState(() => _sending = true);
    try {
      await widget.onSend(text);
      _controller.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Ctrl+V: what the clipboard holds is attached, or the text pasted.
  Future<void> _paste() async {
    final attached = await widget.onPaste?.call() ?? false;
    if (attached || !mounted) return;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !focus.mounted) return;
    Actions.maybeInvoke(
      focus,
      const PasteTextIntent(SelectionChangedCause.keyboard),
    );
  }

  /// The desktop (L2b): Enter sends, Shift+Enter is a new line (the phone's
  /// Enter stays a new line; Send is the button); Ctrl+V attaches an image
  /// or files from the clipboard (L2b2).
  Widget _desktopKeys(BuildContext context, Widget field) {
    if (!DesktopLayout.of(context)) return field;
    void send() => unawaited(_send());
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): send,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): send,
        if (widget.onPaste != null)
          const SingleActivator(LogicalKeyboardKey.keyV, control: true): () =>
              unawaited(_paste()),
      },
      child: field,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    // the desktop's density (design 27): radius 20, “+” 32, send / stop 34,
    // 14 above the pane's bottom edge; the reading column is the margin
    final desktop = DesktopLayout.of(context);
    // the phone: the field's text (Ákos, 12-05: as large as the Claude app's)
    final fieldText = desktop
        ? context.text.bodyLarge!
        : context.text.bodyLarge!.copyWith(fontSize: 17, height: 24 / 17);
    _fieldStyle = fieldText;
    final attachments = widget.attachments;
    final hasContent =
        _controller.text.trim().isNotEmpty ||
        (attachments != null && !attachments.isEmpty);
    final stop = (!hasContent || widget.sendBlocked) && widget.onStop != null;
    final blocked =
        attachments != null &&
        !attachments.isEmpty &&
        !widget.attachmentsAllowed;
    final caption = blocked ? l.attachNeedsConnection : widget.caption;

    final Widget action;
    if (stop) {
      action = _StopPress(
        key: const ValueKey('composer.stopPress'),
        onStop: widget.onStop,
        button: (press) => _RoundButton(
          key: const Key('composer.stop'),
          semantics: l.composerStop,
          icon: DelveIcons.stop,
          filledIcon: true,
          onPressed: press,
          size: desktop ? DelveDesktop.composerSend : null,
        ),
      );
    } else {
      action = _RoundButton(
        key: const Key('composer.send'),
        semantics: l.composerSend,
        icon: DelveIcons.send,
        onPressed: _canSend && !_sending && !widget.sendBlocked ? _send : null,
        size: desktop ? DelveDesktop.composerSend : null,
      );
    }

    // the desktop: at least 16 from the panes on either side, however narrow
    // the content pane is (the reading column's own room counts)
    final gutter = desktop
        ? math.max(0.0, DelveTokens.space4 - ReadingColumn.room(context))
        : 0.0;
    // edge-to-edge (main.dart): keep clear of the system navigation bar; with
    // the keyboard open the inset is 0 (the keyboard already pushes us up).
    // I1c (iOS): the box is the field's – `+`, Thinking and send keep the
    // keyboard up, a touch anywhere else puts it away
    return TextFieldTapRegion(
      enabled: ProviderScope.containerOf(
        context,
        listen: false,
      ).read(platformCapsProvider).keyboardTapAway,
      child: Padding(
        padding: desktop
            ? EdgeInsets.fromLTRB(
                gutter,
                0,
                gutter,
                DelveDesktop.composerBottom,
              )
            : EdgeInsets.fromLTRB(
                DelveTokens.space3,
                0,
                DelveTokens.space3,
                DelveTokens.space2 + MediaQuery.paddingOf(context).bottom,
              ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.queued > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DelveTokens.space3,
                  0,
                  DelveTokens.space3,
                  DelveTokens.space2,
                ),
                child: Row(
                  children: [
                    SymbolIcon(
                      DelveIcons.scheduleSend,
                      size: DelveTokens.iconSm,
                      color: d.textMuted,
                    ),
                    const SizedBox(width: DelveTokens.space2),
                    Expanded(
                      child: Text(
                        l.composerQueued(widget.queued),
                        key: const Key('composer.queued'),
                        style: context.text.labelMedium!.copyWith(
                          color: d.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              key: const Key('composer.box'),
              // the desktop (L2b2): as high as its content – no empty half
              constraints: BoxConstraints(
                minHeight: desktop ? 0 : DelveTokens.composerMin,
              ),
              // the phone: 4 at the sides and the bottom, so the 36 dp circles
              // in their 48 dp targets keep 10 dp from the inner edge
              padding: desktop
                  ? const EdgeInsets.fromLTRB(6, 4, 6, 6)
                  : const EdgeInsets.fromLTRB(
                      _phoneInset,
                      DelveTokens.space2,
                      _phoneInset,
                      _phoneInset,
                    ),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                // the phone: the outline of the More tiles, the bottom bar and
                // the assistant's pill; the desktop keeps its quieter one
                border: Border.all(
                  color: desktop ? cs.outlineVariant : cs.outline,
                  width: DelveTokens.hairline,
                ),
                borderRadius: BorderRadius.circular(
                  desktop ? DelveDesktop.composerRadius : DelveTokens.rxl,
                ),
                boxShadow: DelveTokens.elevation1,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (attachments != null)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: desktop
                            ? 0
                            : DelveTokens.space2 - _phoneInset,
                      ),
                      child: DraftAttachmentStrip(controller: attachments),
                    ),
                  _desktopKeys(
                    context,
                    KeyedSubtree(
                      key: _field,
                      child: TextField(
                        key: const Key('composer.field'),
                        controller: _controller,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 6,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: fieldText,
                        decoration: InputDecoration(
                          hintText: widget.hintText ?? l.composerHint,
                          hintStyle: fieldText.copyWith(color: d.textMuted),
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          // the desktop (Ákos, 12-05): 6 more above and below
                          // the text – the box grows, the row stays at its bottom
                          contentPadding: desktop
                              ? const EdgeInsets.fromLTRB(10, 14, 10, 12)
                              : const EdgeInsets.fromLTRB(
                                  10 + DelveTokens.space2 - _phoneInset,
                                  6,
                                  10 + DelveTokens.space2 - _phoneInset,
                                  8,
                                ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    // “+”, the pill and send on one centre line (the desktop
                    // too, Ákos 12-05: the General pill sat 8 dp high)
                    children: [
                      _RoundButton(
                        key: const Key('composer.add'),
                        semantics: l.composerAttach,
                        icon: DelveIcons.add,
                        tonal: true,
                        onPressed: widget.onAdd,
                        size: desktop ? DelveDesktop.composerAdd : null,
                        tooltip: desktop ? l.desktopComposerAttach : null,
                      ),
                      // the phone: 8 dp from the circle to the pill (the
                      // circle stands 6 inside its target)
                      for (final w in widget.leading) ...[
                        SizedBox(
                          width: desktop
                              ? DelveTokens.space2
                              : DelveTokens.space2 -
                                    (DelveTokens.touchTarget -
                                            DelveTokens.composerButton) /
                                        2,
                        ),
                        w,
                      ],
                      const Spacer(),
                      AnimatedSwitcher(
                        duration: DelveTokens.fast,
                        child: action,
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: DelveTokens.short,
                    alignment: Alignment.topLeft,
                    child: caption == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            // where it was (68 from the box's edge) on the
                            // phone
                            padding: EdgeInsets.only(
                              left: desktop
                                  ? DelveDesktop.composerAdd +
                                        DelveTokens.space3
                                  : DelveTokens.touchTarget +
                                        DelveTokens.space4,
                              bottom: DelveTokens.space1,
                            ),
                            child: Text(
                              caption,
                              key: const Key('composer.caption'),
                              style: context.text.labelSmall!.copyWith(
                                color: d.textMuted,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The phone's inner padding at the sides and the bottom of the box.
const double _phoneInset = 4;

/// Stop (H2b, M3): the disc presses in to 0.88 and comes back on the
/// bouncy spring, with `stop` as it is pressed. Reduced motion: it does not
/// move; the haptic stays.
class _StopPress extends StatefulWidget {
  const _StopPress({super.key, required this.onStop, required this.button});

  /// Pressed in to this.
  static const double pressed = 0.88;
  static const Duration down = Duration(milliseconds: 90);

  final VoidCallback? onStop;

  /// The button, with what its press does.
  final Widget Function(VoidCallback? press) button;

  @override
  State<_StopPress> createState() => _StopPressState();
}

class _StopPressState extends State<_StopPress>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _scale;

  @override
  void initState() {
    super.initState();
    _scale = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _press() {
    final stop = widget.onStop;
    if (stop == null) return;
    context.haptic(HapticRecipe.stop);
    if (!MediaQuery.disableAnimationsOf(context)) {
      unawaited(
        _scale
            .animateTo(
              _StopPress.pressed,
              duration: _StopPress.down,
              curve: Curves.easeOutCubic,
            )
            .then((_) {
              if (!mounted) return;
              unawaited(
                _scale.animateWith(
                  SpringSimulation(
                    DelveMotion.bouncy,
                    _StopPress.pressed,
                    1,
                    0,
                    snapToEnd: true,
                  ),
                ),
              );
            }),
      );
    }
    stop();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    builder: (context, button) =>
        Transform.scale(scale: _scale.value, child: button),
    child: widget.button(widget.onStop == null ? null : _press),
  );
}

/// 36 dp circle in a 48 dp hit box; on the desktop a [size] circle that is
/// its own hit box.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.semantics,
    required this.icon,
    required this.onPressed,
    this.filledIcon = false,
    this.tonal = false,
    this.size,
    this.tooltip,
  });

  final String semantics;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filledIcon;

  /// surface-3 instead of accent.
  final bool tonal;

  /// The desktop's circle (32 for “+”, 34 for send / stop); null: the
  /// phone's 36 in 48.
  final double? size;

  /// The desktop's tooltip (with the key).
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final enabled = onPressed != null;
    final Color bg;
    final Color fg;
    if (tonal) {
      bg = cs.surfaceContainerHigh;
      fg = enabled ? cs.onSurface : d.textDisabled;
    } else if (enabled) {
      bg = cs.primary;
      fg = cs.onPrimary;
    } else {
      bg = cs.surfaceContainerHigh;
      fg = d.textDisabled;
    }
    final size = this.size;
    final button = Semantics(
      button: true,
      enabled: enabled,
      label: semantics,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size ?? DelveTokens.touchTarget,
        child: Center(
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size ?? DelveTokens.composerButton,
                child: Center(
                  child: SymbolIcon(
                    icon,
                    size: size == null ? 22 : 18,
                    filled: filledIcon,
                    color: fg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final tip = tooltip;
    return tip == null ? button : Tooltip(message: tip, child: button);
  }
}

/// Thinking on/off for this conversation (h 32, radius full, 48 dp hit
/// box; the desktop: 28, its own hit box). Only the word – no icon (Ákos,
/// 12-05). ON: the selection (accent container) - a selection, not an
/// action (round 13e); OFF: 1 dp outline. Null [onChanged] disables it (no
/// server).
class ThinkingPill extends StatelessWidget {
  const ThinkingPill({super.key, required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final enabled = onChanged != null;
    final Color fg;
    final Color bg;
    final BorderSide side;
    if (!enabled) {
      fg = d.textDisabled;
      bg = Colors.transparent;
      side = BorderSide(color: cs.outlineVariant);
    } else if (on) {
      fg = cs.onPrimaryContainer;
      bg = cs.primaryContainer;
      side = BorderSide.none;
    } else {
      fg = cs.onSurfaceVariant;
      bg = Colors.transparent;
      side = BorderSide(color: cs.outline);
    }
    // the desktop: a 28 pill that is its own hit box
    final desktop = DesktopLayout.of(context);
    return Semantics(
      toggled: on,
      enabled: enabled,
      label: l.composerThinking,
      excludeSemantics: true,
      child: SizedBox(
        height: desktop ? DelveDesktop.thinkingPill : DelveTokens.touchTarget,
        child: Center(
          child: AnimatedContainer(
            duration: DelveTokens.short,
            curve: Curves.easeOutCubic,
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
                key: const Key('composer.thinking'),
                onTap: enabled ? () => onChanged!(!on) : null,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: thinkingPillPadding(desktop: desktop),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      l.composerThinking,
                      style: context.text.labelLarge!.copyWith(color: fg),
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

/// The Thinking pills' side padding (no icon since 12-05): 14 on the
/// phone's 32 dp pill, 12 on the desktop's 28.
double thinkingPillPadding({required bool desktop}) =>
    desktop ? DelveTokens.space3 : 14;
