import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:uuid/uuid.dart';

import '../api/models/notes.dart';
import '../api/rest_client.dart';
import '../l10n/app_localizations.dart';
import '../notes/notes_mailbox.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/widgets/note_card.dart' show NoteIcons;
import '../ui/widgets/page_scaffolds.dart';

// J6 (DS 38 (e) – (g)): hold Send in the assistant to save the text as a
// note. The assistant never opens the notes database (2499.): the note goes
// to the mailbox (`notes-inbox/<id>.json`) the main app takes in, and – once
// its Undo has passed, with the socket up – to the server too.

/// The default folder's pill, when nothing better is known.
const FolderPill kDefaultFolderPill = FolderPill(
  id: kDefaultNoteFolderId,
  name: kDefaultNoteFolderName,
  kind: NoteKind.notes,
  isDefault: true,
);

/// The pills for a hold: the main app's snapshot (the default folder first,
/// then by last use); without one, the server's folders (the default one
/// first, then by their place); without those, the default folder alone.
/// At most [DelveAssistant.folders].
Future<List<FolderPill>> loadAssistFolders(
  NotesMailbox mailbox, {
  DelveApi? api,
}) async {
  var pills = const <FolderPill>[];
  try {
    pills = (await mailbox.readFolders())?.folders ?? const [];
  } on Object {
    pills = const [];
  }
  if (pills.isEmpty && api != null) {
    try {
      final server =
          (await api.noteFolders()).folders
              .map((s) => s.folder)
              .where((f) => !f.deleted)
              .toList()
            ..sort((a, b) {
              final da = a.isDefault || a.id == kDefaultNoteFolderId;
              final db = b.isDefault || b.id == kDefaultNoteFolderId;
              if (da != db) return da ? -1 : 1;
              final p = a.position.compareTo(b.position);
              return p != 0 ? p : a.name.compareTo(b.name);
            });
      pills = [
        for (final f in server)
          FolderPill(
            id: f.id,
            name: f.name,
            kind: f.kind,
            isDefault: f.isDefault || f.id == kDefaultNoteFolderId,
          ),
      ];
    } on Object {
      pills = const [];
    }
  }
  if (pills.isEmpty) return const [kDefaultFolderPill];
  // the default one nearest the disc, whatever the file says
  final sorted = [
    ...pills.where((p) => p.isDefault),
    ...pills.where((p) => !p.isDefault),
  ];
  if (!sorted.first.isDefault) sorted.insert(0, kDefaultFolderPill);
  return sorted.take(DelveAssistant.folders).toList();
}

/// [text] as a note of [folder]: in a checklist folder a task (its first
/// line the title, the rest its text), else a plain note (all of it the
/// text).
MailboxNote assistNote(
  String text,
  FolderPill folder, {
  required String id,
  required DateTime at,
}) {
  final t = text.trim();
  var title = '';
  var body = t;
  if (folder.kind == NoteKind.checklist) {
    final cut = t.indexOf('\n');
    title = cut < 0 ? t : t.substring(0, cut).trim();
    body = cut < 0 ? '' : t.substring(cut + 1).trim();
  }
  return MailboxNote(
    id: id,
    title: title,
    body: body,
    folderId: folder.isDefault ? kDefaultNoteFolderId : folder.id,
    createdAt: at.toUtc(),
  );
}

/// A new note's id (UUIDv7, as the main app makes them).
String newAssistNoteId() => const Uuid().v7();

/// [note] as the server's `POST /api/v1/notes` takes it.
NoteNew assistNoteNew(MailboxNote note) => NoteNew(
  id: note.id,
  title: note.title,
  body: note.body,
  folderId: note.folderId,
  createdAt: note.createdAt,
);

/// [note] once the server has it (the main app then takes it as the
/// server's: only what changes later is its own).
MailboxNote assistNoteSent(MailboxNote note) => MailboxNote(
  id: note.id,
  title: note.title,
  body: note.body,
  folderId: note.folderId,
  createdAt: note.createdAt,
  sent: true,
);

/// The folders' pills over the assistant's pill while Send is held (DS 38
/// (e)): one column right-aligned to the disc ([right] from the screen's
/// right edge), its bottom [bottom] from the screen's top; the default
/// folder nearest. [out]: they come out of the disc ([disc]'s centre),
/// [DelveAssistant.folderStagger] apart, the nearest first, on the bouncy
/// spring; not [out]: they fall back into it, the farthest first, on the
/// snappy one, then [onGone]. [hot]: the one under the finger – lifted,
/// ink. Nothing here takes a touch; the hold asks [pillAt].
class AssistFolderPills extends StatefulWidget {
  const AssistFolderPills({
    super.key,
    required this.folders,
    required this.disc,
    required this.bottom,
    required this.right,
    required this.out,
    this.hot,
    this.onGone,
  });

  final List<FolderPill> folders;
  final Rect disc;
  final double bottom;
  final double right;
  final bool out;
  final int? hot;
  final VoidCallback? onGone;

  @override
  State<AssistFolderPills> createState() => AssistFolderPillsState();
}

class AssistFolderPillsState extends State<AssistFolderPills>
    with SingleTickerProviderStateMixin {
  /// Seconds since they started out (or back).
  late final AnimationController _clock;

  /// Where each one was when they started back (1: in its place).
  List<double> _from = const [];
  bool _back = false;
  final _keys = <GlobalKey>[];

  /// Reduced motion (read in didChangeDependencies: not in initState).
  bool _reduced = false;
  bool _started = false;

  static final _outSim = SpringSimulation(DelveMotion.bouncy, 0, 1, 0);

  static double _seconds(Duration d) => d.inMicroseconds / 1e6;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController.unbounded(vsync: this)..addListener(_ticked);
    _syncKeys();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    if (widget.out) _goOut();
  }

  @override
  void didUpdateWidget(AssistFolderPills oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncKeys();
    if (widget.out && !oldWidget.out) _goOut();
    if (!widget.out && oldWidget.out) _goBack();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _syncKeys() {
    while (_keys.length < widget.folders.length) {
      _keys.add(GlobalKey());
    }
  }

  void _goOut() {
    _back = false;
    if (_reduced) {
      _clock.value = 10;
      return;
    }
    _clock
      ..value = 0
      ..animateTo(
        10,
        duration: const Duration(seconds: 10),
        curve: Curves.linear,
      );
  }

  void _goBack() {
    _from = [for (var i = 0; i < widget.folders.length; i++) _at(i)];
    _back = true;
    if (_reduced) {
      _clock.stop();
      // (during the surface's build: after it)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onGone?.call();
      });
      return;
    }
    _clock
      ..value = 0
      ..animateTo(
        10,
        duration: const Duration(seconds: 10),
        curve: Curves.linear,
      );
  }

  /// Back in the disc: done.
  void _ticked() {
    if (!_back || !_clock.isAnimating) return;
    final n = widget.folders.length;
    final last = _seconds(DelveAssistant.folderBack) * (n - 1);
    final sim = SpringSimulation(DelveMotion.snappy, 1, 0, 0);
    if (_clock.value > last && sim.isDone(_clock.value - last)) {
      _clock.stop();
      widget.onGone?.call();
    }
  }

  /// How far pill [i] is out of the disc (0: in it, 1: in its place; a
  /// little past 1 while it swings).
  double _at(int i) {
    final t = _clock.value;
    final n = widget.folders.length;
    if (!_back) {
      final s = t - _seconds(DelveAssistant.folderStagger) * i;
      if (s <= 0) return 0;
      return _outSim.isDone(s) ? 1 : _outSim.x(s);
    }
    final from = i < _from.length ? _from[i] : 1.0;
    final s = t - _seconds(DelveAssistant.folderBack) * (n - 1 - i);
    if (s <= 0) return from;
    final sim = SpringSimulation(DelveMotion.snappy, from, 0, 0);
    return sim.isDone(s) ? 0 : sim.x(s).clamp(0.0, 2.0);
  }

  /// Where a text lands in pill [i] (N1152): its middle as it stands lit
  /// (lifted about its right end); null when it is not laid out.
  Offset? landingOf(int i) {
    if (i < 0 || i >= _keys.length) return null;
    final box = _keys[i].currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final r = box.localToGlobal(Offset.zero) & box.size;
    return Offset(
      r.right - r.width * DelveAssistant.folderHot / 2,
      r.center.dy,
    );
  }

  /// The pill at [global] (its place, a little around it), or null.
  int? pillAt(Offset global) {
    for (var i = 0; i < widget.folders.length && i < _keys.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      // to the screen's right edge, and 4 dp above and under
      final zone = Rect.fromLTRB(
        rect.left - 8,
        rect.top - 4,
        double.infinity,
        rect.bottom + 4,
      );
      if (zone.contains(global)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final folders = widget.folders;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < folders.length; i++)
              Positioned(
                right: widget.right,
                top:
                    widget.bottom -
                    DelveAssistant.folderHeight -
                    i * DelveAssistant.folderPitch,
                child: _Toward(
                  key: _keys[i],
                  target: widget.disc.center,
                  at: _at(i),
                  child: _FolderPillFace(
                    folder: folders[i],
                    hot: widget.hot == i,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A pill [at] of the way out of [target] (a screen point): its centre
/// from there to its place, its scale from [DelveAssistant.folderFrom] to
/// 1, faded in over the first 40 %. Its own place (for a hold's finger) is
/// where the layout put it.
class _Toward extends StatelessWidget {
  const _Toward({
    super.key,
    required this.target,
    required this.at,
    required this.child,
  });

  final Offset target;
  final double at;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: (at / 0.4).clamp(0.0, 1.0),
    child: _TowardPaint(target: target, at: at, child: child),
  );
}

class _TowardPaint extends SingleChildRenderObjectWidget {
  const _TowardPaint({required this.target, required this.at, super.child});

  final Offset target;
  final double at;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderToward(target: target, at: at);

  @override
  void updateRenderObject(BuildContext context, _RenderToward renderObject) {
    renderObject
      ..target = target
      ..at = at;
  }
}

class _RenderToward extends RenderProxyBox {
  _RenderToward({required Offset target, required double at})
    : _target = target,
      _at = at;

  Offset _target;
  set target(Offset v) {
    if (v == _target) return;
    _target = v;
    markNeedsPaint();
  }

  double _at;
  set at(double v) {
    if (v == _at) return;
    _at = v;
    markNeedsPaint();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _at <= 0) return;
    // the screen is the stack's: a paint offset is a screen point
    final centre = localToGlobal(size.center(Offset.zero));
    final shift = (_target - centre) * (1 - _at);
    final scale = lerpDouble(DelveAssistant.folderFrom, 1, _at)!;
    final c = offset + size.center(Offset.zero);
    final m = Matrix4.translationValues(c.dx + shift.dx, c.dy + shift.dy, 0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
      ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0));
    context.pushTransform(needsCompositing, Offset.zero, m, (context, _) {
      context.paintChild(child!, offset);
    });
  }
}

/// One folder's pill: 40 high, radius 20, `surface-3`, 1 dp `outline`; the
/// type glyph 18 `text-secondary` and the name (labelLarge 14 / 20). [hot]:
/// lifted to [DelveAssistant.folderHot], ink (on the snappy spring).
class _FolderPillFace extends StatefulWidget {
  const _FolderPillFace({required this.folder, required this.hot});

  final FolderPill folder;
  final bool hot;

  @override
  State<_FolderPillFace> createState() => _FolderPillFaceState();
}

class _FolderPillFaceState extends State<_FolderPillFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hot;

  @override
  void initState() {
    super.initState();
    _hot = AnimationController.unbounded(
      vsync: this,
      value: widget.hot ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(_FolderPillFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hot == oldWidget.hot) return;
    final to = widget.hot ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _hot.value = to;
      return;
    }
    _hot.animateWith(
      SpringSimulation(DelveMotion.snappy, _hot.value, to, _hot.velocity),
    );
  }

  @override
  void dispose() {
    _hot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final folder = widget.folder;
    final glyph = folder.kind == NoteKind.checklist
        ? NoteIcons.checklistFolder
        : NoteIcons.notesFolder;
    return AnimatedBuilder(
      animation: _hot,
      builder: (context, _) {
        final h = _hot.value;
        final c = h.clamp(0.0, 1.0);
        final fill = Color.lerp(cs.surfaceContainerHigh, cs.primary, c)!;
        final fg = Color.lerp(cs.onSurfaceVariant, cs.onPrimary, c)!;
        final text = Color.lerp(cs.onSurface, cs.onPrimary, c)!;
        return Transform.scale(
          scale: 1 + (DelveAssistant.folderHot - 1) * h,
          alignment: Alignment.centerRight,
          child: Container(
            key: ValueKey('assist.folder.${folder.id}'),
            height: DelveAssistant.folderHeight,
            padding: const EdgeInsets.only(left: 12, right: 14),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(DelveAssistant.folderRadius),
              border: Border.all(
                color: Color.lerp(cs.outline, cs.primary, c)!,
                width: DelveTokens.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SymbolIcon(glyph, size: DelveAssistant.folderGlyph, color: fg),
                const SizedBox(width: DelveTokens.space2),
                Text(
                  folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelLarge!.copyWith(
                    fontSize: 14,
                    height: 20 / 14,
                    color: text,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A saved text on its way into its pill (N1152, DS 38 (e)): from where it
/// stood in the field ([from], the field with its padding) its middle goes
/// to [to], shrinking to [DelveAssistant.flyTo] and fading over the last
/// 60 %, in [DelveAssistant.flyIn]; then [onDone]. Takes no touch.
class AssistTextFlight extends StatefulWidget {
  const AssistTextFlight({
    super.key,
    required this.text,
    required this.from,
    required this.to,
    required this.style,
    required this.onDone,
  });

  final String text;
  final Rect from;
  final Offset to;
  final TextStyle style;
  final VoidCallback onDone;

  @override
  State<AssistTextFlight> createState() => _AssistTextFlightState();
}

class _AssistTextFlightState extends State<AssistTextFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(vsync: this, duration: DelveAssistant.flyIn)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final from = widget.from;
    return Positioned(
      left: from.left,
      top: from.top,
      width: from.width,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, child) {
            final t = Curves.easeInOutCubic.transform(_run.value);
            return Opacity(
              opacity: 1 - const Interval(0.4, 1).transform(_run.value),
              child: Transform.translate(
                offset: (widget.to - from.center) * t,
                child: Transform.scale(
                  scale: lerpDouble(1, DelveAssistant.flyTo, t)!,
                  child: child,
                ),
              ),
            );
          },
          // as the field lays it out (its padding, its style)
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Text(
              widget.text,
              style: widget.style,
              maxLines: 5,
              overflow: TextOverflow.clip,
            ),
          ),
        ),
      ),
    );
  }
}

/// The saved card (DS 38 (e)): 48 high, radius 16, `surface-3`,
/// `elevation-1`: `check_circle` 18 `ok` · “Saved to Lola” · Open · Undo
/// (text buttons, `signal`, at its right end). It rises
/// [DelveAssistant.savedRise] as it fades in. J6b: as wide as the pill, in
/// a row of its own above the chips (Ákos 12-13).
class AssistSavedCard extends StatelessWidget {
  const AssistSavedCard({
    super.key,
    required this.folder,
    required this.onOpen,
    required this.onUndo,
  });

  final String folder;
  final VoidCallback onOpen;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final button = TextButton.styleFrom(
      foregroundColor: d.signal,
      minimumSize: const Size(48, 40),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: context.text.labelLarge,
    );
    final card = Container(
      key: const Key('assist.saved'),
      height: DelveAssistant.savedHeight,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(DelveAssistant.savedRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          SymbolIcon(DelveIcons.ok, size: 18, color: d.okFg, filled: true),
          const SizedBox(width: DelveTokens.space2),
          Expanded(
            child: Text(
              l.assistNoteSaved(folder),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodyMedium!.copyWith(color: cs.onSurface),
            ),
          ),
          const SizedBox(width: DelveTokens.space1),
          TextButton(
            key: const Key('assist.saved.open'),
            style: button,
            onPressed: onOpen,
            child: Text(l.assistNoteOpen),
          ),
          TextButton(
            key: const Key('assist.saved.undo'),
            style: button,
            onPressed: onUndo,
            child: Text(l.notesUndo),
          ),
        ],
      ),
    );
    if (reduced) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: DelveAssistant.savedIn,
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, DelveAssistant.savedRise * (1 - v)),
          child: child,
        ),
      ),
      child: card,
    );
  }
}
