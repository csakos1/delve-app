import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../api/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_memory.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'delve_sheet.dart' show SpringCurve;
import 'page_scaffolds.dart';

/// The memory's own glyphs (round 20).
abstract final class MemoryIcons {
  static const IconData suggestions = Symbols.auto_awesome_rounded;
  static const IconData decision = Symbols.gavel_rounded;
  static const IconData open = Symbols.help_rounded;
  static const IconData todo = Symbols.task_alt_rounded;
}

/// The order of the sections: what still waits first.
const List<MemoryKind> kMemoryOrder = [
  MemoryKind.open,
  MemoryKind.todo,
  MemoryKind.decision,
  MemoryKind.preference,
  MemoryKind.fact,
];

IconData memoryIcon(MemoryKind kind) => switch (kind) {
  MemoryKind.fact => DelveIcons.info,
  MemoryKind.decision => MemoryIcons.decision,
  MemoryKind.open => MemoryIcons.open,
  MemoryKind.preference => DelveIcons.projectSettings,
  MemoryKind.todo => MemoryIcons.todo,
};

/// An entry's kind in a word.
String memoryWord(AppLocalizations l, MemoryKind kind) => switch (kind) {
  MemoryKind.fact => l.memoryFact,
  MemoryKind.decision => l.memoryDecision,
  MemoryKind.open => l.memoryOpen,
  MemoryKind.preference => l.memoryPreference,
  MemoryKind.todo => l.memoryTodo,
};

/// A section's name.
String memoryHead(AppLocalizations l, MemoryKind kind) => switch (kind) {
  MemoryKind.fact => l.memoryFacts,
  MemoryKind.decision => l.memoryDecisions,
  MemoryKind.open => l.memoryOpens,
  MemoryKind.preference => l.memoryPreferences,
  MemoryKind.todo => l.memoryTodos,
};

/// Whether an entry of [kind] can be closed: what is done with once – a
/// decision, an open item, a to-do. Facts and preferences are changed or
/// deleted.
bool memoryCloses(MemoryKind kind) => switch (kind) {
  MemoryKind.open || MemoryKind.todo || MemoryKind.decision => true,
  MemoryKind.fact || MemoryKind.preference => false,
};

/// Who wrote [entry] and in which chat: “you”, “agent · J8b-3 terv”,
/// “handoff · …”, “digest”; [chat] null: a chat the phone does not know.
String memorySource(AppLocalizations l, ProjectMemory entry, String? chat) => [
  switch (entry.source) {
    'agent' => l.memorySourceAgent,
    'handoff' => l.memorySourceHandoff,
    'digest' => l.memorySourceDigest,
    _ => l.memorySourceYou,
  },
  ?chat,
].join(' · ');

/// Where the waiting [proposals] came from, when all came from one place:
/// “from the handoff of 20 Dec”, “from the agent”; null: from several.
String? memoryProposalsFrom(
  AppLocalizations l,
  List<ProjectMemory> proposals,
  DateTime now,
) {
  final sources = {for (final p in proposals) p.source};
  if (sources.length != 1) return null;
  final last = proposals
      .map((p) => p.createdAt)
      .nonNulls
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  return switch (sources.single) {
    'handoff' when last != null => l.memoryFromHandoff(listTime(last, now)),
    'agent' => l.memoryFromAgent,
    'digest' => l.memoryFromDigest,
    _ => null,
  };
}

/// An entry's limits on the server (`projects/core.py`).
const int kMemoryTextMax = 600;
const int kMemoryNoteMax = 300;

/// A message as the text of a new entry: at most [kMemoryTextMax]
/// characters, cut after a word.
String memoryTextOf(String message) {
  final text = message.trim();
  if (text.length <= kMemoryTextMax) return text;
  final cut = text.substring(0, kMemoryTextMax);
  final end = cut.lastIndexOf(RegExp(r'\s'));
  return (end > kMemoryTextMax ~/ 2 ? cut.substring(0, end) : cut).trimRight();
}

/// A memory chip: 22 high, radius 6, a glyph and a word. An entry's kind
/// (`surface-4`; only an open item is `warn`), a proposal that closes an
/// entry, or – outlined – that an entry is closed.
class MemoryChip extends StatelessWidget {
  const MemoryChip.kind(MemoryKind this.kind, {super.key}) : _closed = false;

  /// “close”: a proposal to close an entry.
  const MemoryChip.close({super.key}) : kind = null, _closed = false;

  /// “closed”: outlined.
  const MemoryChip.closed({super.key}) : kind = null, _closed = true;

  final MemoryKind? kind;
  final bool _closed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final k = kind;
    final warn = k == MemoryKind.open;
    final fg = warn ? d.warnFg : cs.onSurfaceVariant;
    final border = warn
        ? d.warnBorder
        : _closed
        ? cs.outlineVariant
        : null;
    return Container(
      height: DelveMemory.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: warn
            ? d.warnBg
            : _closed
            ? null
            : cs.surfaceContainerHighest,
        border: border == null
            ? null
            : Border.all(color: border, width: DelveTokens.hairline),
        borderRadius: BorderRadius.circular(DelveMemory.chipRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(
            k == null ? DelveIcons.ok : memoryIcon(k),
            size: DelveMemory.chipGlyph,
            filled: warn,
            color: fg,
          ),
          const SizedBox(width: DelveTokens.space1),
          Text(
            k != null
                ? memoryWord(l, k)
                : _closed
                ? l.memoryClosed
                : l.memoryClose,
            style: context.text.labelMedium!.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// An entry of the memory: its number, its kind, `cloud` when it goes to
/// cloud chats and the date; the text; who wrote it. A closed one is struck,
/// with its closing note and [onReopen].
class MemoryEntryRow extends StatelessWidget {
  const MemoryEntryRow({
    super.key,
    required this.entry,
    required this.source,
    required this.onTap,
    this.onReopen,
  });

  final ProjectMemory entry;

  /// [memorySource].
  final String source;
  final VoidCallback? onTap;
  final VoidCallback? onReopen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final closed = entry.state == MemoryState.closed;
    final at = closed ? entry.closedAt : entry.createdAt;
    final note = entry.closedNote?.trim() ?? '';
    final muted = context.text.labelMedium!.copyWith(color: d.textMuted);
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      highlightColor: cs.surfaceContainerLow,
      child: Padding(
        padding: DelveMemory.entryPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '#${entry.no}',
                  style: DelveText.monoSmall.copyWith(
                    fontSize: 12,
                    height: 16 / 12,
                    color: d.textMuted,
                  ),
                ),
                const SizedBox(width: DelveTokens.space2),
                MemoryChip.kind(entry.kind),
                if (closed) ...[
                  const SizedBox(width: DelveTokens.space1),
                  const MemoryChip.closed(),
                ],
                if (entry.cloud) ...[
                  const SizedBox(width: DelveTokens.space2),
                  SymbolIcon(
                    DelveIcons.cloud,
                    key: const Key('memory.cloud'),
                    size: DelveMemory.cloud,
                    color: d.textMuted,
                  ),
                ],
                const Spacer(),
                if (at != null)
                  Text(listTime(at, DateTime.now()), style: muted),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              entry.text,
              key: const Key('memory.text'),
              style: closed
                  ? context.text.bodyMedium!.copyWith(
                      color: d.textMuted,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: d.textMuted,
                    )
                  : context.text.bodyMedium,
            ),
            if (closed && note.isNotEmpty) ...[
              const SizedBox(height: DelveTokens.space1),
              Text(
                '“$note”',
                style: context.text.bodyMedium!.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: DelveTokens.space1),
            Row(
              children: [
                Expanded(
                  child: Text(
                    source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                if (onReopen != null)
                  TextButton(
                    key: const Key('memory.reopen'),
                    onPressed: onReopen,
                    child: Text(l.memoryReopen),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A suggestion in the card: its kind – or “close” and the entry it closes –,
/// its text, and three 36 dp controls: reject, edit, accept (ink).
class MemorySuggestionRow extends StatelessWidget {
  const MemorySuggestionRow({
    super.key,
    required this.entry,
    required this.closes,
    required this.busy,
    required this.accepted,
    required this.onReject,
    required this.onEdit,
    required this.onAccept,
  });

  final ProjectMemory entry;

  /// The entry it closes, if it is a proposal to close one the phone has.
  final ProjectMemory? closes;

  /// The server is asked: the controls wait.
  final bool busy;

  /// It was accepted and leaves: the check pops and is `ok`.
  final bool accepted;
  final VoidCallback onReject;
  final VoidCallback onEdit;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final closing = entry.closesId != null;
    final target = closes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (closing)
                const MemoryChip.close()
              else
                MemoryChip.kind(entry.kind),
              const Spacer(),
              _Control(
                key: Key('memory.reject.${entry.id}'),
                icon: DelveIcons.close,
                label: l.memoryReject,
                onTap: busy ? null : onReject,
              ),
              _Control(
                key: Key('memory.edit.${entry.id}'),
                icon: DelveIcons.rename,
                label: l.memoryEdit,
                onTap: busy ? null : onEdit,
              ),
              _Control(
                key: Key('memory.accept.${entry.id}'),
                icon: DelveIcons.check,
                label: l.memoryAccept,
                ink: true,
                done: accepted,
                onTap: busy ? null : onAccept,
              ),
            ],
          ),
          if (closing)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                target == null
                    ? l.memoryClosesNo(entry.closesNo ?? 0)
                    : '${l.memoryClosesNo(target.no)} · ${target.text}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium!.copyWith(color: d.textMuted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              entry.text,
              key: const Key('memory.suggestion'),
              style: context.text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// A suggestion's round control: 36 in a 44 dp target; [ink] the accept
/// disc, [done] its check popped in `ok`.
class _Control extends StatelessWidget {
  const _Control({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.ink = false,
    this.done = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool ink;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final on = onTap != null;
    final disc = SizedBox.square(
      dimension: DelveMemory.control,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: done
              ? d.okFg
              : ink
              ? (on ? cs.primary : cs.surfaceContainerHighest)
              : cs.surfaceContainerHigh,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: SymbolIcon(
            icon,
            size: DelveMemory.controlGlyph,
            color: ink && (on || done)
                ? cs.onPrimary
                : on
                ? cs.onSurfaceVariant
                : d.textDisabled,
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: done && !MediaQuery.disableAnimationsOf(context)
                ? TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.7, end: 1),
                    duration: const Duration(milliseconds: 260),
                    curve: const SpringCurve(DelveMotion.bouncy, 0.26),
                    builder: (_, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: disc,
                  )
                : disc,
          ),
        ),
      ),
    );
  }
}

/// How a row of the memory moves.
enum MemoryMove {
  /// It stands.
  none,

  /// It grows in.
  arrive,

  /// An accepted one: out to the right, then its room closes.
  accept,

  /// A rejected one: out to the left.
  reject,

  /// It folds where it stood (it is somewhere else now).
  fold,
}

/// A row that comes or goes ([MemoryMove]), after [delay]; [onEnd] when it
/// has. Reduced motion: whoever builds it asks for [MemoryMove.none].
class MemoryMotion extends StatefulWidget {
  const MemoryMotion({
    super.key,
    required this.child,
    this.move = MemoryMove.none,
    this.delay = Duration.zero,
    this.onEnd,
  });

  final Widget child;
  final MemoryMove move;
  final Duration delay;
  final VoidCallback? onEnd;

  @override
  State<MemoryMotion> createState() => _MemoryMotionState();
}

class _MemoryMotionState extends State<MemoryMotion>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onEnd?.call();
      });
    _go();
  }

  @override
  void didUpdateWidget(MemoryMotion old) {
    super.didUpdateWidget(old);
    if (old.move != widget.move) _go();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    final way = switch (widget.move) {
      MemoryMove.none => null,
      MemoryMove.arrive || MemoryMove.fold => DelveMemory.fold,
      MemoryMove.accept || MemoryMove.reject => DelveMemory.leave,
    };
    if (way == null) {
      _c.stop();
      return;
    }
    _c.duration = widget.delay + way;
    unawaited(_c.forward(from: 0));
  }

  /// How far it is on its way after [MemoryMotion.delay], 0 – 1.
  double get _way {
    final whole = _c.duration?.inMicroseconds ?? 0;
    final wait = widget.delay.inMicroseconds;
    if (whole <= wait) return _c.value;
    return ((_c.value * whole - wait) / (whole - wait)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final t = _way;
      final move = widget.move;
      var slide = 0.0;
      var shown = 1.0;
      var room = 1.0;
      switch (move) {
        case MemoryMove.none:
          break;
        case MemoryMove.arrive:
          room = Curves.easeOutCubic.transform(t);
          shown = t;
        case MemoryMove.fold:
          room = 1 - Curves.easeInOutCubic.transform(t);
          shown = 1 - t;
        case MemoryMove.accept || MemoryMove.reject:
          const from = DelveMemory.leaveClose;
          final out = (t / DelveMemory.leaveOut).clamp(0.0, 1.0);
          final close = ((t - from) / (1 - from)).clamp(0.0, 1.0);
          slide =
              Curves.easeInCubic.transform(out) *
              (move == MemoryMove.accept ? 1 : -1);
          shown = 1 - out;
          room = 1 - Curves.easeInOutCubic.transform(close);
      }
      return ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: room,
          child: Opacity(
            opacity: shown,
            child: FractionalTranslation(
              translation: Offset(slide, 0),
              child: IgnorePointer(
                ignoring: move != MemoryMove.none && move != MemoryMove.arrive,
                child: child,
              ),
            ),
          ),
        ),
      );
    },
    child: widget.child,
  );
}

/// [child] lit with `accent-container` as it comes, the light fading in
/// 600 ms; [onEnd] when it is out (a row built again later is not lit).
class MemoryLight extends StatelessWidget {
  const MemoryLight({
    super.key,
    required this.on,
    required this.child,
    this.onEnd,
  });

  final bool on;
  final Widget child;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    final light = context.colors.primaryContainer;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: on ? 1 : 0, end: 0),
      duration: DelveMemory.light,
      onEnd: onEnd,
      builder: (_, v, child) => ColoredBox(
        color: light.withValues(alpha: light.a * v),
        child: child,
      ),
      child: child,
    );
  }
}
