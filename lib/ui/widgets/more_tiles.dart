import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../api/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../../mirror/mirror_controller.dart';
import '../../notes/note_text.dart';
import '../../sync/connection_status.dart';
import '../../terminal/desktop_clipboard.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'actions_ui.dart';
import 'machine_ui.dart';
import 'page_scaffolds.dart';
import 'pressable.dart';

/// How a More tile's second line speaks (B2a, round 13e): two stand-out
/// states only – a problem (an error or a warning: icon + words in the
/// status colour) and something new (a signal dot + words in text-primary);
/// a problem wins over something new.
enum MoreLineKind { plain, alert, warn, fresh }

/// A tile's live line: numbers first, one line, never a sentence. A tile
/// without one (the value is unknown: not loaded yet, an older server) shows
/// its description – never a spinner or a dash.
@immutable
class MoreLine {
  const MoreLine(this.text, [this.kind = MoreLineKind.plain]);

  final String text;
  final MoreLineKind kind;

  @override
  bool operator ==(Object other) =>
      other is MoreLine && other.text == text && other.kind == kind;

  @override
  int get hashCode => Object.hash(text, kind);

  @override
  String toString() => 'MoreLine($text, ${kind.name})';
}

/// A part of the line, or nothing: parts are joined with ` · `.
MoreLine? _joined(List<String> parts) =>
    parts.isEmpty ? null : MoreLine(parts.join(' · '));

String _llamaWord(AppLocalizations l, String status) => switch (status) {
  'running' => l.systemStateOk,
  'loading' => l.systemStateLoading,
  'starting' => l.systemStateStarting,
  'stopping' => l.systemStateStopping,
  'stopped' => l.systemStateStopped,
  'failed' => l.systemStateFailed,
  'down' => l.systemStateDown,
  _ => l.systemStateUnknown,
};

/// System: `ok · 54 °C` – llama-server's state (ok while it runs) and the
/// CPU's temperature (API 32; from an older server the hottest GPU's); a
/// problem: `1 service down` (the helper, Hermes, llama-server); a warning:
/// `Hermes degraded`.
MoreLine? systemLine(AppLocalizations l, SystemInfo? info) {
  if (info == null) return null;
  var down = 0;
  if (!info.helper.ok) down++;
  if (info.hermes.status == 'down') down++;
  if (info.llama.status == 'failed' || info.llama.status == 'down') down++;
  if (down > 0) {
    return MoreLine(l.moreLineServicesDown(down), MoreLineKind.alert);
  }
  if (info.hermes.status == 'degraded') {
    return MoreLine(l.moreLineHermesDegraded, MoreLineKind.warn);
  }
  final temps = [for (final g in info.gpus ?? const <GpuInfo>[]) ?g.tempC];
  final cpu = info.cpu?.tempC;
  return _joined([
    _llamaWord(l, info.llama.status),
    if (cpu != null)
      l.moreLineDegrees(cpu.round().toString())
    else if (temps.isNotEmpty)
      l.moreLineDegrees(temps.reduce(math.max).round().toString()),
  ]);
}

/// Machine: `All units ok`; a problem: `1 failed unit` or a file system or
/// disk that needs attention (`disk 83 % · Nearly full`, a warning or an
/// error as the server judged it).
MoreLine? machineLine(AppLocalizations l, Machine? machine) {
  if (machine == null) return null;
  final units = machine.units;
  if (units.error == null && units.failed > 0) {
    return MoreLine(l.moreLineFailedUnits(units.failed), MoreLineKind.alert);
  }
  final disks = machine.disks;
  final bad =
      disks.state == MachineState.alert || disks.state == MachineState.warn;
  if (disks.error == null && bad) {
    final kind = disks.state == MachineState.alert
        ? MoreLineKind.alert
        : MoreLineKind.warn;
    String? reason(List<String> reasons) =>
        reasons.isEmpty ? null : machineReason(l, reasons.first);
    for (final f in disks.filesystems) {
      if (f.state != disks.state) continue;
      final pct = f.usedPct;
      final text = [
        if (pct != null) l.moreLineDisk(pctText(pct)),
        ?reason(f.reasons),
      ].join(' · ');
      return MoreLine(text.isEmpty ? machineWord(l, f.state) : text, kind);
    }
    for (final d in disks.disks) {
      if (d.state != disks.state) continue;
      return MoreLine([d.name, ?reason(d.reasons)].join(' · '), kind);
    }
    return MoreLine(machineWord(l, disks.state), kind);
  }
  if (units.error == null && units.state == MachineState.ok) {
    return MoreLine(l.moreLineUnitsOk);
  }
  return null;
}

/// Timeline: `last 00:14 · reflector` – the newest row's time and title.
/// Actions: the one done last – `17:05 · cache cleaned`; a warning when it
/// failed – `17:05 · Restart Hermes failed`.
MoreLine? actionsLine(AppLocalizations l, ActionList? list, DateTime now) {
  final row = list?.latest;
  final last = row?.last;
  final name = row?.action;
  if (last == null || name == null) return null;
  final what = switch (name) {
    ActionName.hermesRestart => l.moreLineActionHermes,
    ActionName.updatesCheck => l.moreLineActionUpdates,
    ActionName.waterLevel => l.moreLineActionWater,
    ActionName.smartRefresh => l.moreLineActionSmart,
    ActionName.pacmanCache => l.moreLineActionCache,
    ActionName.reboot => l.moreLineActionReboot,
    ActionName.poweroff => l.moreLineActionPowerOff,
  };
  final time = clockTime(last.at, now);
  return last.result == ActionResult.failed
      ? MoreLine(
          l.moreLineAction(time, l.moreLineActionFailed(actionTitle(l, name))),
          MoreLineKind.warn,
        )
      : MoreLine(l.moreLineAction(time, what));
}

MoreLine? timelineLine(AppLocalizations l, TimelineEvent? last, DateTime now) =>
    last == null
    ? null
    : MoreLine(l.moreLineTimeline(clockTime(last.at, now), last.title));

/// Observability: `21.4 tok/s · 312k tok` – the generation speed now (as
/// the System view has it) and today's tokens.
MoreLine? observabilityLine(AppLocalizations l, double? tps, int? tokens) =>
    _joined([
      if (tps != null) l.systemTps(tps.toStringAsFixed(1)),
      if (tokens != null) l.moreLineTokens(compactCount(tokens)),
    ]);

/// Schedules: `3 active · next 07:30`; a problem: `1 failed` (an enabled
/// one whose last run failed).
MoreLine? schedulesLine(
  AppLocalizations l,
  List<Schedule>? items,
  DateTime now,
) {
  if (items == null || items.isEmpty) return null;
  final on = [
    for (final s in items)
      if (s.enabled) s,
  ];
  final failed = on.where((s) => s.lastStatus == 'failed').length;
  if (failed > 0) {
    return MoreLine(l.moreLineFailed(failed), MoreLineKind.alert);
  }
  DateTime? next;
  for (final s in on) {
    final at = s.nextRunAt;
    if (at != null && (next == null || at.isBefore(next))) next = at;
  }
  return _joined([
    l.moreLineActive(on.length),
    if (next != null) l.moreLineNext(clockTime(next, now)),
  ]);
}

/// Notes (J4a, `more.notesTile`): `24 notes · 3 open tasks` (open: a
/// checklist folder's tasks not done, a notes folder's unchecked items);
/// with nothing open the last changed note's name; with no note none (the
/// description).
MoreLine? notesLine(AppLocalizations l, NotesOverview? overview) {
  if (overview == null || overview.notes == 0) return null;
  if (overview.open > 0) {
    return MoreLine(
      '${l.settingsNotesCount(overview.notes)} · '
      '${l.moreLineOpenTasks(overview.open)}',
    );
  }
  return MoreLine(
    overview.last.isEmpty
        ? l.settingsNotesCount(overview.notes)
        : overview.last,
  );
}

/// Watches: `4 active`; something new: `2 new hits` (the last day's);
/// a problem: `1 error`.
MoreLine? watchesLine(AppLocalizations l, List<Watch>? items) {
  if (items == null || items.isEmpty) return null;
  final errors = items.where((w) => w.failing && !w.paused).length;
  if (errors > 0) {
    return MoreLine(l.moreLineErrors(errors), MoreLineKind.alert);
  }
  final hits = items.fold<int>(0, (n, w) => n + w.hits24h);
  if (hits > 0) {
    return MoreLine(l.moreLineNewHits(hits), MoreLineKind.fresh);
  }
  return MoreLine(l.moreLineActive(items.where((w) => !w.paused).length));
}

/// News: `2 must-read · 12 unread` – the last day's must-reads of every
/// topic (API 32; none, or an older server: `46 today`, how many came) and
/// how many of them are unread.
MoreLine? newsLine(AppLocalizations l, List<NewsSection>? sections) {
  if (sections == null) return null;
  final today = sections.fold<int>(0, (n, s) => n + s.count);
  final unread = sections.fold<int>(0, (n, s) => n + s.fresh);
  final must = sections.fold<int>(0, (n, s) => n + s.must);
  return _joined([
    // the must-reads of the day first (API 32), else how many came
    if (must > 0) l.moreLineMust(must) else l.moreLineToday(today),
    if (unread > 0) l.moreLineUnread(unread),
  ]);
}

/// About me: `3 sections · 2 topics` of the profile.
MoreLine? personaLine(AppLocalizations l, Persona? p) {
  if (p == null || !p.available) return null;
  return _joined([
    l.moreLineSections(p.sections.length),
    if (p.topics.isNotEmpty) l.moreLineTopics(p.topics.length),
  ]);
}

/// Clipboard: the last transfer of this session (nothing moves by itself,
/// and the desktop's clipboard is read only on a tap).
MoreLine? clipboardLine(
  AppLocalizations l,
  ClipboardTransfer? last,
  DateTime now,
) => switch (last) {
  null => null,
  ClipboardTransfer(direction: ClipboardDirection.toDesktop, :final at) =>
    MoreLine(l.moreLineSentAt(clockTime(at, now))),
  ClipboardTransfer(:final at) => MoreLine(
    l.moreLineFetchedAt(clockTime(at, now)),
  ),
};

/// Mirroring: `On · 6 apps` or `Off`.
MoreLine? mirrorLine(AppLocalizations l, MirrorView view) {
  final s = view.state;
  if (!view.loaded || s == null) return null;
  if (!s.enabled || !s.granted) return MoreLine(l.moreLineMirrorOff);
  return MoreLine(l.moreLineMirrorOn(s.apps.where((a) => a.selected).length));
}

/// Settings: `Pixel 9 Pro XL · server 0.9.2`; a problem: `Server
/// unreachable` while the connection waits to try again.
MoreLine? settingsLine(
  AppLocalizations l, {
  String? device,
  String? version,
  ConnectionStatus? status,
}) {
  if (status?.phase == ConnectionPhase.backoff) {
    return MoreLine(l.moreLineUnreachable, MoreLineKind.alert);
  }
  return _joined([?device, if (version != null) l.moreLineServer(version)]);
}

/// A More tile (B2a · Outline): 1 dp outline around surface-1, radius 16,
/// padding 12 / 14, min height 76 – the icon (22, text-secondary) and the
/// title (titleSmall, one line) over the live line; [wide] (the odd tile of
/// a section, full width): min height 64, one row with a chevron. Pressed
/// surface-2 (the outline stays), focused a 2 dp signal ring 2 dp outside;
/// the whole tile is the target. Without [onTap] it is dim: a page that is
/// not there yet (a project's tiles until PR2b, 2817).
class MoreTile extends StatefulWidget {
  const MoreTile({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.line,
    required this.onTap,
    this.wide = false,
    this.lineKey,
  });

  final IconData icon;
  final String title;

  /// Shown while [line] is null.
  final String description;
  final MoreLine? line;

  /// Null: it does not open.
  final VoidCallback? onTap;
  final bool wide;
  final Key? lineKey;

  static const double radius = DelveTokens.rlg;
  static const double minHeight = 76;
  static const double wideMinHeight = 64;
  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 12,
  );

  @override
  State<MoreTile> createState() => _MoreTileState();
}

class _MoreTileState extends State<MoreTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final line = widget.line ?? MoreLine(widget.description);
    final on = widget.onTap != null;
    final lineText = _MoreLineText(key: widget.lineKey, line: line, dim: !on);
    final icon = SymbolIcon(
      widget.icon,
      size: 22,
      color: on ? cs.onSurfaceVariant : d.textDisabled,
    );
    final name = Text(
      widget.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: on
          ? context.text.titleSmall
          : context.text.titleSmall!.copyWith(color: d.textDisabled),
    );
    // H5a-7: the title flies to the bar of the page the tile opens (one that
    // opens nothing is no source: its title would be taken for its page's)
    final title = on ? ContainerTitle(child: name) : name;
    final Widget content = widget.wide
        ? Row(
            children: [
              icon,
              const SizedBox(width: DelveTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [title, lineText],
                ),
              ),
              const SizedBox(width: DelveTokens.space2),
              SymbolIcon(DelveIcons.chevronRight, size: 22, color: d.textMuted),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  icon,
                  const SizedBox(width: 10),
                  Expanded(child: title),
                ],
              ),
              const SizedBox(height: DelveTokens.space1),
              lineText,
            ],
          );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MoreTile.radius),
      side: BorderSide(
        color: on ? cs.outline : cs.outlineVariant,
        width: DelveTokens.hairline,
      ),
    );
    // H1b: the tile gives under the finger
    final tile = Pressable(
      enabled: on,
      child: Semantics(
        button: true,
        enabled: on,
        label: '${widget.title}, ${line.text}',
        onTap: widget.onTap,
        excludeSemantics: true,
        child: Material(
          color: cs.surfaceContainerLow,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onFocusChange: (f) => setState(() => _focused = f),
            customBorder: shape,
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.pressed)
                  ? cs.surfaceContainer
                  : Colors.transparent,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: widget.wide
                    ? MoreTile.wideMinHeight
                    : MoreTile.minHeight,
              ),
              child: Padding(padding: MoreTile.padding, child: content),
            ),
          ),
        ),
      ),
    );
    if (!_focused) return tile;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        tile,
        Positioned(
          left: -4,
          top: -4,
          right: -4,
          bottom: -4,
          child: IgnorePointer(
            child: DecoratedBox(
              key: const Key('more.focusRing'),
              decoration: BoxDecoration(
                border: Border.all(color: d.signal, width: 2),
                borderRadius: BorderRadius.circular(MoreTile.radius + 4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The line in its style: bodySmall 13 / 18 text-secondary; a problem
/// with its filled 15 dp icon and the words in the status colour (500);
/// something new after a 6 dp signal dot in text-primary (500).
class _MoreLineText extends StatelessWidget {
  const _MoreLineText({super.key, required this.line, this.dim = false});

  final MoreLine line;

  /// The tile does not open: the words alone, `text-disabled`.
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final base = context.text.bodySmall!.copyWith(
      fontSize: 13,
      height: 18 / 13,
      letterSpacing: 0,
      color: dim ? d.textDisabled : cs.onSurfaceVariant,
    );
    Text words(TextStyle style) => Text(
      line.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    Widget lead(Widget mark, TextStyle style) => Row(
      children: [
        mark,
        const SizedBox(width: 6),
        Flexible(child: words(style)),
      ],
    );
    if (dim) return words(base);
    final strong = base.copyWith(fontWeight: FontWeight.w500);
    return switch (line.kind) {
      MoreLineKind.plain => words(base),
      MoreLineKind.alert => lead(
        SymbolIcon(DelveIcons.error, size: 15, filled: true, color: d.alertFg),
        strong.copyWith(color: d.alertFg),
      ),
      MoreLineKind.warn => lead(
        SymbolIcon(DelveIcons.warning, size: 15, filled: true, color: d.warnFg),
        strong.copyWith(color: d.warnFg),
      ),
      MoreLineKind.fresh => lead(
        Container(
          key: const Key('more.newDot'),
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: d.signal, shape: BoxShape.circle),
        ),
        strong.copyWith(color: cs.onSurface),
      ),
    };
  }
}
