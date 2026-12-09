import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/layout.dart';
import '../../app/router.dart';
import '../../attachments/picker.dart';
import '../../files/files_providers.dart';
import '../../files/files_service.dart';
import '../../files/remote_fs.dart';
import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../terminal/terminal_lock.dart';
import '../../terminal/terminal_providers.dart';
import '../../terminal/terminal_service.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart';
import '../desktop/desktop_row.dart' show DesktopMenuItem, showDesktopMenu;
import '../desktop/files_area.dart';
import '../desktop/intake.dart'
    show
        DesktopDropZone,
        ListCommandSlot,
        ListCommands,
        desktopPasteboardProvider,
        listCommandSlotProvider,
        pickedFromPath,
        pickedOfPaste;
import '../desktop/panes.dart' show InspectorToggle;
import '../shell/app_shell.dart' show kFilesBranch;
import '../shell/nav_bar.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/delve_sheet.dart';
import '../widgets/files_dialogs.dart';
import '../widgets/files_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_ui.dart';
import 'file_preview_screen.dart';

/// 23 Files: the desktop's filesystem as `csakos` sees it, over SFTP on the
/// terminal's key and host, behind the terminal's lock (F1: browse,
/// download, preview; F2a: upload, new folder, rename, trash; F3: several
/// items, Copy / Move → Paste, folder downloads; F3b: the transfers go on in
/// the background, and their notification's Open shows the Transfers sheet).
/// In the desktop layout (L2c4c, 27W-13) the folder is a table in the
/// Files area's content: a click selects ([filesPickProvider]; Ctrl / Shift
/// several), a double click or Enter opens, right-click: the row's menu.
class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({super.key});

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends ConsumerState<FilesScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final FilesService _service = ref.read(filesServiceProvider);
  late final TerminalService _terminal = ref.read(terminalServiceProvider);
  late final ValueNotifier<bool> _wanted = ref.read(transfersWantedProvider);
  StreamSubscription<Transfer>? _finished;
  bool _visible = false;
  bool _promptLock = true;
  bool _unlocking = false;
  String? _unlockProblem;
  Timer? _tick;

  /// Selection mode (23d): the selected paths, in the folder [_selectedIn].
  final Set<String> _selected = {};
  String? _selectedIn;
  bool get _selecting => _selected.isNotEmpty;

  /// The row whose long press began the selection: its check pops in (H3).
  String? _popIn;

  /// Trashes on their way (H3): their rows slide out to the left and their
  /// room closes. [_gone]: the controllers of those over, until the frame
  /// ends.
  final List<_Leave> _leaves = [];
  final List<AnimationController> _gone = [];

  // the desktop's table (L2c4c)
  late final ListCommandSlot _keys;
  late final PageCommandSlot _pageKeys;
  final _tableFocus = FocusNode(debugLabel: 'files.table');
  final _tableScroll = ScrollController(keepScrollOffset: false);
  bool _desktop = false;
  FilesPick _pick = const FilesPick();

  /// The last click: a second one on the same row in time opens it.
  String? _lastTap;
  DateTime? _lastTapAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _finished = _service.finished.listen(_onFinished);
    // read here, not lazily: dispose must not be the first to touch ref
    _keys = ref.read(listCommandSlotProvider);
    _pageKeys = ref.read(pageCommandSlotProvider);
  }

  /// The tab in front and nothing pushed over it – listened to, not depended
  /// on (H5a-4): a page pushed over the Files (a preview) no longer rebuilds
  /// them; they rebuild as they come back in sight (the lock's prompt).
  ValueListenable<TickerModeData>? _mode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mode = TickerMode.getValuesNotifier(context);
    if (mode != _mode) {
      _mode?.removeListener(_visibilityChanged);
      _mode = mode..addListener(_visibilityChanged);
      _visibilityChanged();
    }
  }

  void _visibilityChanged() {
    if (!mounted) return;
    final visible = _mode?.value.enabled ?? false;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) setState(() => _promptLock = true);
    _service.setVisible(visible: visible);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _service.setForeground(foreground: true);
        if (mounted) setState(() => _promptLock = true);
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _service.setForeground(foreground: false);
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _mode?.removeListener(_visibilityChanged);
    _keys.unregister(this);
    _pageKeys.unregister(this);
    _tableFocus.dispose();
    _tableScroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_finished?.cancel());
    _tick?.cancel();
    // the tickers go before the mixin's check
    for (final run in [for (final x in _leaves) x.run, ..._gone]) {
      run.dispose();
    }
    _leaves.clear();
    _gone.clear();
    super.dispose();
  }

  void _onFinished(Transfer t) {
    if (!mounted || !_visible) return;
    // H3: the last of a batch done, the Files in sight: a confirm
    final front = switch (WidgetsBinding.instance.lifecycleState) {
      null || AppLifecycleState.resumed => true,
      _ => false,
    };
    final busy = _service.transfers.any(
      (x) =>
          x.state == TransferState.queued || x.state == TransferState.running,
    );
    if (t.state == TransferState.done && front && !busy) {
      context.haptic(HapticRecipe.confirm, strength: 0.6);
    }
    final l = AppLocalizations.of(context);
    final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (t.toDesktop) {
      final dir = parentPath(t.remotePath);
      final where = tildePath(dir, _service.home);
      if (t.state == TransferState.done) {
        m.showSnackBar(
          SnackBar(
            key: const Key('files.uploaded'),
            content: Row(
              children: [
                SymbolIcon(
                  FileIcons.done,
                  filled: true,
                  size: DelveTokens.iconMd,
                  color: context.delve.okFg,
                ),
                const SizedBox(width: DelveTokens.space2),
                Expanded(
                  child: Text(switch (t.kind) {
                    TransferKind.copy => l.filesCopiedTo(where),
                    TransferKind.move when t.warning != null =>
                      l.filesMovedSourceKept(where, t.warning!),
                    TransferKind.move => l.filesMovedTo(where),
                    _ => l.filesUploaded(where),
                  }),
                ),
              ],
            ),
            action: _service.path == dir
                ? null
                : SnackBarAction(
                    label: l.filesShowFolder,
                    onPressed: () => _open(dir),
                  ),
          ),
        );
      } else {
        m.showSnackBar(
          SnackBar(
            content: Text(
              t.upload
                  ? l.filesUploadFailedFile(t.name, t.error ?? '')
                  : l.filesCopyFailed(t.entry.name, t.error ?? ''),
            ),
          ),
        );
      }
      return;
    }
    if (t.state == TransferState.done && t.folder) {
      m.showSnackBar(
        SnackBar(
          key: const Key('files.saved'),
          content: Text(
            l.filesSaved(
              '${_service.downloadFolder}/${t.phoneFolder ?? t.name}',
            ),
          ),
        ),
      );
      return;
    }
    if (t.state == TransferState.done) {
      m.showSnackBar(
        SnackBar(
          key: const Key('files.saved'),
          content: Row(
            children: [
              SymbolIcon(
                FileIcons.done,
                filled: true,
                size: DelveTokens.iconMd,
                color: context.delve.okFg,
              ),
              const SizedBox(width: DelveTokens.space2),
              Expanded(child: Text(l.filesSaved(_service.downloadFolder))),
            ],
          ),
          action: SnackBarAction(
            label: l.filesOpen,
            onPressed: () => unawaited(_openDownload(t)),
          ),
        ),
      );
    } else {
      m.showSnackBar(
        SnackBar(content: Text(l.filesDownloadFailed(t.name, t.error ?? ''))),
      );
    }
  }

  Future<void> _openDownload(Transfer t) async {
    final ok = await _service.openDownload(t);
    if (ok || !mounted) return;
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.filesNoApp)));
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _unlocking = true;
      _unlockProblem = null;
    });
    final out = await _terminal.unlock(l.filesUnlockReason);
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      _unlockProblem = out.result == UnlockResult.failed
          ? l.termUnlockFailed(out.detail ?? '')
          : null;
    });
    if (!_terminal.lock.locked) unawaited(_service.start());
  }

  // ------------------------------------------------------------ actions

  void _open(String path) => unawaited(_service.open(path));

  void _tapRow(RemoteEntry e) {
    if (_selecting) {
      // H3: one more (or one less) in the selection
      context.haptic(HapticRecipe.segment);
      _toggle(e);
      return;
    }
    if (e.isDir) {
      unawaited(_service.enter(e));
      return;
    }
    if (previewKindOf(e) != PreviewKind.none) {
      // H5a-8: the preview grows out of the row's icon tile
      _preview(e, from: fileSource(e.path));
      return;
    }
    _actions(e);
  }

  /// An image opens with the folder's other images to swipe through (in the
  /// list's order); a text file opens alone. Pushed over the folder (on the
  /// desktop too: its back and an editor's unsaved changes work as on the
  /// phone). [from]: the row's icon tile, when the row was tapped (H5a-8);
  /// from the actions sheet it opens as any page.
  void _preview(RemoteEntry e, {bool edit = false, String? from}) =>
      openFilePreview(context, _service, e, edit: edit, from: from);

  void _download(RemoteEntry e) => _service.download(e);

  // ---------------------------------------------------------- selection

  void _toggle(RemoteEntry e) {
    _terminal.lock.keepAlive();
    // the row that begins a selection: its check pops in as it appears
    if (_selected.isEmpty) {
      _popIn = e.path;
      WidgetsBinding.instance.addPostFrameCallback((_) => _popIn = null);
    }
    setState(() {
      _selectedIn = _service.path;
      if (!_selected.remove(e.path)) _selected.add(e.path);
    });
  }

  void _endSelection() {
    ref.read(filesPickProvider.notifier).clear();
    if (_selected.isEmpty) return;
    setState(_selected.clear);
  }

  /// The selected entries, in the list's order (the desktop: the table's).
  List<RemoteEntry> get _selection {
    final picked = _desktop ? _pick.of(_service.path) : _selected;
    return [
      for (final e in _service.entries ?? const <RemoteEntry>[])
        if (picked.contains(e.path)) e,
    ];
  }

  void _selectAll() {
    context.haptic(HapticRecipe.segment);
    setState(() {
      _selectedIn = _service.path;
      _selected.addAll([
        for (final e in _service.entries ?? const <RemoteEntry>[]) e.path,
      ]);
    });
  }

  void _clip(List<RemoteEntry> items, {required bool cut}) {
    if (items.isEmpty) return;
    _service.setClip(items, cut: cut);
    // the desktop keeps the selection, as a file manager does
    if (!_desktop) _endSelection();
  }

  void _downloadAll(List<RemoteEntry> items) {
    final l = AppLocalizations.of(context);
    final queued = _service.downloadAll(items);
    _endSelection();
    if (queued.isNotEmpty) {
      _snack(l.filesDownloadQueued(_service.downloadFolder));
    }
  }

  Future<void> _copyPaths(List<RemoteEntry> items) async {
    final l = AppLocalizations.of(context);
    context.haptic(HapticRecipe.copy);
    await Clipboard.setData(
      ClipboardData(text: [for (final e in items) e.path].join('\n')),
    );
    if (!mounted) return;
    _endSelection();
    _snack(l.filesPathsCopied(items.length));
  }

  Future<void> _trashAll(List<RemoteEntry> items) async {
    if (items.isEmpty) return;
    final l = AppLocalizations.of(context);
    _endSelection();
    if (items.length == 1) return _toTrashOrDelete(items.single);
    if (!items.any(_service.canTrash)) return _deleteAllForever(items);
    final leave = _leave(items.where(_service.canTrash).toList());
    final TrashResult r;
    try {
      r = await _service.moveAllToTrash(items);
    } on Exception catch (err) {
      _stay(leave);
      _snack(l.filesTrashFailed(writeErrorText(l, err)));
      return;
    }
    if (!mounted) return;
    // what did not go to the trash comes back
    final gone = {for (final i in r.items) i.original};
    _stay(leave, [
      for (final p in leave?.ghosts.keys ?? const <String>[])
        if (!gone.contains(p)) p,
    ]);
    if (r.failed.isNotEmpty) {
      final (name, err) = r.failed.first;
      _snack(l.filesTrashFailedName(name, writeErrorText(l, err)));
    } else if (r.items.isNotEmpty) {
      final trashed = r.items;
      _snack(
        l.filesTrashedCount(trashed.length),
        key: const Key('files.trashed'),
        action: SnackBarAction(
          label: l.filesUndo,
          onPressed: () => unawaited(_undoTrashAll(trashed)),
        ),
      );
    }
    if (r.noTrash.isNotEmpty) {
      await _deleteAllForever(r.noTrash, otherFs: true);
    }
  }

  Future<void> _toTrashOrDelete(RemoteEntry e) =>
      _service.canTrash(e) ? _toTrash(e) : _deleteForever(e);

  Future<void> _undoTrashAll(List<TrashItem> items) async {
    final l = AppLocalizations.of(context);
    _back([for (final i in items) i.original]);
    final failed = await _service.restoreAll(items);
    if (failed.isNotEmpty) {
      _snack(l.trashRestoreFailed(writeErrorText(l, failed.first.$2)));
    }
  }

  /// 23j for several items (no trash for them).
  Future<void> _deleteAllForever(
    List<RemoteEntry> items, {
    bool otherFs = false,
  }) async {
    if (items.length == 1) {
      return _deleteForever(items.single, otherFs: otherFs);
    }
    final l = AppLocalizations.of(context);
    final size = _filesSize(items);
    final ok = await confirmDeleteForever(
      context,
      what: [
        itemsText(l, items.length),
        if (size > 0) sizeText(size),
        tildePath(parentPath(items.first.path), _service.home),
      ].join(' · '),
      body: otherFs ? l.filesNoTrashOtherFs : l.filesNoTrashBody,
    );
    if (!ok || !mounted) return;
    final failed = await _service.deleteAllPermanently(items);
    if (failed.isEmpty) {
      _snack(l.filesDeletedCount(items.length));
    } else {
      final (name, err) = failed.first;
      _snack(l.filesDeleteFailedName(name, writeErrorText(l, err)));
    }
  }

  /// The bytes of the files among [items] (folders are not counted).
  static int _filesSize(List<RemoteEntry> items) => items.fold(
    0,
    (n, e) => e.kind == EntryKind.file && !e.isLink ? n + (e.size ?? 0) : n,
  );

  Future<void> _paste() async {
    final dir = _service.path;
    if (dir == null) return;
    _terminal.lock.keepAlive();
    final l = AppLocalizations.of(context);
    final r = await pasteAsking(context, _service, dir);
    if (r == null || !mounted) return;
    if (r.failed.isNotEmpty) {
      final (name, err) = r.failed.first;
      _snack(l.filesMoveFailed(name, writeErrorText(l, err)));
    } else if (r.moved > 0 && r.queued.isEmpty) {
      _snack(l.filesMovedHere(r.moved), key: const Key('files.moved'));
    }
  }

  /// 23n: Edit, off with the reason the listing already shows (over 1 MB,
  /// or a mode that leaves the login out); the editor checks the rest.
  Widget _editRow(
    RemoteEntry e,
    AppLocalizations l,
    Widget Function(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      String? hint,
      bool alert,
      bool enabled,
    })
    row,
  ) {
    final user = _service.user;
    final size = e.size;
    final tooBig = size != null && size > kEditMax;
    final readOnly = !tooBig && !listingWritable(e, user);
    return row(
      'edit',
      FileIcons.edit,
      l.editorEdit,
      () => _preview(e, edit: true),
      hint: tooBig
          ? l.editorEditTooBig
          : readOnly
          ? l.editorBlockReadOnly(user)
          : null,
      enabled: !tooBig && !readOnly,
    );
  }

  Future<void> _copyPath(RemoteEntry e) async {
    final l = AppLocalizations.of(context);
    context.haptic(HapticRecipe.copy);
    await Clipboard.setData(ClipboardData(text: e.path));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.filesPathCopied)));
  }

  void _snack(String text, {SnackBarAction? action, Key? key}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(key: key, content: Text(text), action: action));
  }

  /// The folder on screen as the upload sheet names it.
  String _folderName(String dir) => dir == _service.home
      ? AppLocalizations.of(context).filesQuickHome
      : dir == '/'
      ? '/'
      : baseName(dir);

  Future<void> _upload() async {
    final dir = _service.path;
    if (dir == null) return;
    _terminal.lock.keepAlive();
    final picked = await pickForUpload(
      context,
      ref.read(attachmentPickerProvider),
      folder: _folderName(dir),
      path: tildePath(dir, _service.home),
    );
    if (picked == null) return;
    if (!mounted) return;
    await uploadAsking(context, _service, dir, picked);
  }

  Future<void> _newFolder() async {
    final dir = _service.path;
    if (dir == null) return;
    _terminal.lock.keepAlive();
    final l = AppLocalizations.of(context);
    await showNameDialog(
      context,
      title: l.filesNewFolder,
      action: l.filesCreate,
      submit: (name) async {
        try {
          await _service.makeFolder(name, dir: dir);
          return null;
        } on Exception catch (e) {
          return writeErrorText(l, e);
        }
      },
    );
  }

  Future<void> _rename(RemoteEntry e) async {
    _terminal.lock.keepAlive();
    final l = AppLocalizations.of(context);
    await showNameDialog(
      context,
      title: l.filesRename,
      action: l.filesRenameAction,
      initial: e.name,
      submit: (name) async {
        try {
          await _service.renameEntry(e, name);
          return null;
        } on Exception catch (err) {
          return writeErrorText(l, err);
        }
      },
    );
  }

  Future<void> _toTrash(RemoteEntry e) async {
    final l = AppLocalizations.of(context);
    final leave = _leave([e]);
    try {
      final item = await _service.moveToTrash(e);
      _snack(
        l.filesTrashed(e.name),
        key: const Key('files.trashed'),
        action: SnackBarAction(
          label: l.filesUndo,
          onPressed: () => unawaited(_undoTrash(item)),
        ),
      );
    } on NoTrash {
      _stay(leave);
      if (mounted) await _deleteForever(e, otherFs: true);
    } on Exception catch (err) {
      _stay(leave);
      _snack(l.filesTrashFailed(writeErrorText(l, err)));
    }
  }

  // ------------------------------------------------------- leaving rows

  /// H3: [items] go to the trash – `whoosh`; on the phone their rows slide
  /// out to the left and their room closes ([_Leave]). Null when nothing
  /// moves (the desktop, reduced motion, rows not on the list).
  _Leave? _leave(List<RemoteEntry> items) {
    context.haptic(HapticRecipe.whoosh);
    final list = _service.entries;
    final dir = _service.path;
    if (list == null ||
        dir == null ||
        _desktop ||
        MediaQuery.disableAnimationsOf(context)) {
      return null;
    }
    final at = {for (var i = 0; i < list.length; i++) list[i].path: i};
    final ghosts = {
      for (final e in items)
        if (at[e.path] case final i?) e.path: (i, e),
    };
    if (ghosts.isEmpty) return null;
    final run = AnimationController(vsync: this, duration: _Leave.length);
    final leave = _Leave(dir, run, ghosts);
    setState(() => _leaves.add(leave));
    unawaited(run.forward());
    return leave;
  }

  /// These rows stay after all (the trash failed for them): back at once.
  /// Null [paths]: all of [leave]'s.
  void _stay(_Leave? leave, [Iterable<String>? paths]) {
    if (leave == null || !mounted) return;
    setState(() {
      if (paths == null) {
        leave.ghosts.clear();
      } else {
        paths.toList().forEach(leave.ghosts.remove);
      }
      if (leave.ghosts.isEmpty) _drop(leave);
    });
  }

  /// Undo brings [paths] back: no leave keeps them hidden any more.
  void _back(List<String> paths) {
    for (final leave in [..._leaves]) {
      _stay(leave, paths.where(leave.ghosts.containsKey));
    }
  }

  /// [leave] is over: it stops now, its controller goes after the frame
  /// (the list still listens to it now).
  void _drop(_Leave leave) {
    final run = leave.run..stop();
    _leaves.remove(leave);
    _gone.add(run);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_gone.remove(run)) run.dispose();
    });
  }

  /// The rows on the list now: the folder's, and those that left it still
  /// sliding out, back at their places. Leaves of another folder, and those
  /// done whose rows the folder no longer has, are over.
  List<RemoteEntry> _shown(String? dir, List<RemoteEntry> entries) {
    if (_leaves.isEmpty) return entries;
    final there = {for (final e in entries) e.path};
    for (final leave in [..._leaves]) {
      if (leave.dir != dir ||
          (leave.run.isCompleted &&
              leave.ghosts.keys.every((p) => !there.contains(p)))) {
        _drop(leave);
      }
    }
    final ghosts = [
      for (final leave in _leaves)
        if (!leave.run.isCompleted)
          for (final g in leave.ghosts.entries)
            if (!there.contains(g.key)) g.value,
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (ghosts.isEmpty) return entries;
    final out = [...entries];
    for (final (i, e) in ghosts) {
      out.insert(math.min(i, out.length), e);
    }
    return out;
  }

  /// A leaving row: how far it has slid out (0–1) and how much of its room
  /// is left (1–0); null for a row that stays.
  ({double out, double room})? _leavingOf(String path) {
    for (final leave in _leaves) {
      if (!leave.ghosts.containsKey(path)) continue;
      final t = leave.run.value;
      return (
        out: _Leave.slide.transform(t),
        room: 1 - _Leave.close.transform(t),
      );
    }
    return null;
  }

  Future<void> _undoTrash(TrashItem item) async {
    final l = AppLocalizations.of(context);
    _back([item.original]);
    try {
      await _service.restore(item, onConflict: ConflictChoice.keepBoth);
    } on Exception catch (err) {
      _snack(l.trashRestoreFailed(writeErrorText(l, err)));
    }
  }

  /// 23j: no trash (outside home, or another filesystem inside it).
  Future<void> _deleteForever(RemoteEntry e, {bool otherFs = false}) async {
    final l = AppLocalizations.of(context);
    final ok = await confirmDeleteForever(
      context,
      what: [
        tildePath(e.path, _service.home),
        if (!e.isDir && e.size != null) sizeText(e.size!),
      ].join(' · '),
      body: otherFs ? l.filesNoTrashOtherFs : l.filesNoTrashBody,
    );
    if (!ok || !mounted) return;
    try {
      await _service.deletePermanently(e);
      _snack(l.filesDeleted(e.name));
    } on Exception catch (err) {
      _snack(l.filesDeleteFailed(writeErrorText(l, err)));
    }
  }

  void _actions(RemoteEntry e) {
    _terminal.lock.keepAlive();
    final l = AppLocalizations.of(context);
    unawaited(
      showDelveSheet<void>(
        context: context,
        // over the shell's snackbar (Moved to trash · Undo) and the nav
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) {
          Widget row(
            String key,
            IconData icon,
            String label,
            VoidCallback onTap, {
            String? hint,
            bool alert = false,
            bool enabled = true,
          }) => ListTile(
            key: Key('files.act.$key'),
            enabled: enabled,
            minTileHeight: DelveTokens.touchTarget,
            leading: SymbolIcon(
              icon,
              size: 22,
              color: alert ? ctx.delve.alertFg : ctx.colors.onSurfaceVariant,
            ),
            title: Text(
              label,
              style: ctx.text.bodyLarge!.copyWith(
                color: alert ? ctx.delve.alertFg : null,
              ),
            ),
            subtitle: hint == null
                ? null
                : Text(
                    hint,
                    style: ctx.text.bodySmall!.copyWith(
                      color: ctx.delve.textMuted,
                    ),
                  ),
            onTap: () {
              Navigator.of(ctx).pop();
              onTap();
            },
          );
          final meta = [
            if (!e.isDir && e.size != null) sizeText(e.size!),
            if (e.modified != null) fileTime(e.modified!, DateTime.now()),
          ].join(' · ');
          final owner = [?e.modeText, ?e.owner].join(' ');
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DelveTokens.space5,
                      0,
                      DelveTokens.space5,
                      DelveTokens.space3,
                    ),
                    child: Row(
                      children: [
                        FileTile(entry: e),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name,
                                style: ctx.text.titleSmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (meta.isNotEmpty)
                                Text(
                                  meta,
                                  style: ctx.text.labelMedium!.copyWith(
                                    color: ctx.delve.textMuted,
                                  ),
                                ),
                              Text(
                                [
                                  if (owner.isNotEmpty) owner,
                                  tildePath(e.path, _service.home),
                                ].join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: DelveText.monoSmall.copyWith(
                                  color: ctx.delve.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  if (e.isDir)
                    row('open', FileIcons.folderOpen, l.filesActOpen, () {
                      unawaited(_service.enter(e));
                    }),
                  if (e.kind != EntryKind.other)
                    row(
                      'download',
                      FileIcons.download,
                      l.filesActDownload,
                      () => _download(e),
                      hint: e.isDir
                          ? l.filesActDownloadFolderHint(
                              '${_service.downloadFolder}/${phoneName(e.name)}',
                            )
                          : l.filesActDownloadHint(_service.downloadFolder),
                    ),
                  if (previewKindOf(e) != PreviewKind.none)
                    row(
                      'preview',
                      FileIcons.preview,
                      l.filesActPreview,
                      () => _preview(e),
                    ),
                  if (previewKindOf(e) == PreviewKind.text && !e.isDir)
                    _editRow(e, l, row),
                  if (e.isLink && !e.linkBroken)
                    row('target', FileIcons.goTo, l.filesActGoToTarget, () {
                      final target = normalizePath(
                        e.link!,
                        from: parentPath(e.path),
                      );
                      _open(e.isDir ? target : parentPath(target));
                    }),
                  row(
                    'rename',
                    FileIcons.rename,
                    l.filesRename,
                    () => unawaited(_rename(e)),
                  ),
                  row(
                    'copy',
                    FileIcons.copy,
                    l.filesActCopy,
                    () => _clip([e], cut: false),
                  ),
                  row(
                    'move',
                    FileIcons.move,
                    l.filesActMove,
                    () => _clip([e], cut: true),
                  ),
                  row(
                    'copyPath',
                    FileIcons.copyPath,
                    l.filesActCopyPath,
                    () => unawaited(_copyPath(e)),
                  ),
                  const Divider(height: 1),
                  if (_service.canTrash(e))
                    row(
                      'trash',
                      FileIcons.trash,
                      l.filesActTrash,
                      () => unawaited(_toTrash(e)),
                      alert: true,
                    )
                  else
                    row(
                      'deleteForever',
                      FileIcons.deleteForever,
                      l.filesActDeleteForever,
                      () => unawaited(_deleteForever(e)),
                      alert: true,
                    ),
                  const SizedBox(height: DelveTokens.space2),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _menu(BuildContext anchor) async {
    final l = AppLocalizations.of(context);
    // where the menu opens: measured before the trash count is awaited
    final box = anchor.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );
    int? trash;
    try {
      trash = await _service.trashCount().timeout(
        const Duration(milliseconds: 600),
        onTimeout: () => null,
      );
    } on Exception {
      trash = null;
    }
    if (!mounted) return;
    PopupMenuItem<String> sortItem(SortKey key, String label) => PopupMenuItem(
      key: Key('files.sort.${key.name}'),
      value: 'sort.${key.name}',
      child: Row(
        children: [
          SymbolIcon(
            _service.sort == key ? FileIcons.radioOn : FileIcons.radioOff,
            size: DelveTokens.iconMd,
            color: _service.sort == key
                ? context.delve.signal
                : context.colors.onSurfaceVariant,
          ),
          const SizedBox(width: DelveTokens.space3),
          Text(label),
        ],
      ),
    );
    final choice = await showMenu<String>(
      context: context,
      position: position,
      items: [
        CheckedPopupMenuItem(
          key: const Key('files.menu.hidden'),
          value: 'hidden',
          checked: _service.showHidden,
          child: Text(l.filesMenuHidden),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(l.filesMenuSortBy, style: context.text.labelMedium),
        ),
        sortItem(SortKey.name, l.filesSortName),
        sortItem(SortKey.size, l.filesSortSize),
        sortItem(SortKey.modified, l.filesSortDate),
        const PopupMenuDivider(),
        PopupMenuItem(
          key: const Key('files.menu.newFolder'),
          value: 'newFolder',
          enabled: _service.path != null,
          child: Text(l.filesNewFolder),
        ),
        PopupMenuItem(
          key: const Key('files.menu.trash'),
          value: 'trash',
          child: Text(trash == null ? l.filesTrash : l.filesTrashCount(trash)),
        ),
        PopupMenuItem(
          key: const Key('files.menu.refresh'),
          value: 'refresh',
          child: Text(l.filesMenuRefresh),
        ),
      ],
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'hidden':
        _service.setShowHidden(show: !_service.showHidden);
      case 'refresh':
        unawaited(_service.refresh());
      case 'newFolder':
        unawaited(_newFolder());
      case 'trash':
        _terminal.lock.keepAlive();
        // over the folder (the desktop's Files area too)
        unawaited(context.push<void>(Routes.filesTrash));
      case final String c when c.startsWith('sort.'):
        final key = SortKey.values.byName(c.substring(5));
        if (key != _service.sort) _service.sortBy(key);
    }
  }

  void _transfers() {
    unawaited(
      showDelveSheet<void>(
        context: context,
        // over the shell's snackbar (Moved to trash · Undo) and the nav
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => _TransfersSheet(
          service: _service,
          onOpen: (t) {
            if (t.toDesktop) {
              Navigator.of(ctx).pop();
              _open(parentPath(t.remotePath));
            } else {
              unawaited(_openDownload(t));
            }
          },
        ),
      ),
    );
  }

  // -------------------------------------------------------------- build

  List<QuickLocation> _quick(AppLocalizations l) {
    final home = _service.home;
    return [
      if (home != null) ...[
        QuickLocation(FileIcons.home, l.filesQuickHome, home),
        QuickLocation(
          FileIcons.download,
          l.filesQuickDownloads,
          joinPath(home, 'Downloads'),
        ),
        QuickLocation(
          FileIcons.documents,
          l.filesQuickDocuments,
          joinPath(home, 'Documents'),
        ),
      ],
    ];
  }

  String _headerText(AppLocalizations l) {
    final s = _service;
    final parts = <String>[];
    if (s.entries != null) {
      parts.add(
        s.hiddenCount > 0 && !s.showHidden
            ? l.filesShownHidden(
                (s.totalCount - s.hiddenCount).toString(),
                s.hiddenCount.toString(),
              )
            : itemsText(l, s.totalCount),
      );
    }
    final m = s.mountHere;
    if (m != null) {
      parts.add(m.fsType);
      if (m.size != null) parts.add(sizeText(m.size!));
      if (m.usedFraction case final f?) {
        parts.add(l.filesUsedPct((f * 100).round()));
      }
    }
    return parts.join(' · ');
  }

  String _meta(AppLocalizations l, RemoteEntry e, DateTime now) {
    if (e.linkBroken) return l.filesBrokenLink(e.link ?? '?');
    if (e.isLink) return l.filesLinkTo(tildePath(e.link!, _service.home));
    final date = e.modified == null ? null : fileTime(e.modified!, now);
    if (e.isDir) {
      final n = _service.countOf(e);
      final known = _service.countKnown(e);
      if (known && n == null) {
        return l.filesDeniedRow(e.owner ?? '?');
      }
      return [if (n != null) itemsText(l, n), ?date].join(' · ');
    }
    final size = e.size == null ? null : sizeText(e.size!);
    return [?size, ?date].join(' · ');
  }

  /// A state page (not set up, locked, refused): the phone's top-level page,
  /// on the desktop the content's 48 px header.
  Widget _page(AppLocalizations l, Widget child) => _desktop
      ? DesktopPage(title: l.navFiles, inspectorToggle: true, child: child)
      : TopLevelPage(title: l.navFiles, large: true, child: child);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    _desktop = DesktopLayout.of(context);
    _pick = ref.watch(filesPickProvider);
    if (_desktop) _registerKeys();
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([_service, _terminal, _wanted]),
        builder: (context, _) {
          final s = _service;
          if (!_desktop) _offerUpload();
          if (!_terminal.ready) {
            return _page(l, const Center(child: CircularProgressIndicator()));
          }
          if (s.phase == FilesPhase.notSetUp) {
            return _page(
              l,
              FilesMessage(
                key: const Key('files.notSetUp'),
                icon: FileIcons.executable,
                title: l.filesNotSetUpTitle,
                body: Text(l.filesNotSetUpBody),
                actions: [
                  FilledButton(
                    key: const Key('files.openTerminal'),
                    onPressed: () => context.go(Routes.terminal),
                    child: Text(l.filesOpenTerminal),
                  ),
                ],
              ),
            );
          }
          if (_terminal.lock.locked) {
            if (_promptLock && _visible && !_unlocking) {
              _promptLock = false;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) unawaited(_unlock());
              });
            }
            return _page(
              l,
              _Locked(
                busy: _unlocking,
                problem: _unlockProblem,
                onUnlock: _unlock,
              ),
            );
          }
          if (s.phase == FilesPhase.hostKeyChanged ||
              s.phase == FilesPhase.denied) {
            final changed = s.phase == FilesPhase.hostKeyChanged;
            return _page(
              l,
              FilesMessage(
                key: Key(changed ? 'files.hostKeyChanged' : 'files.keyDenied'),
                icon: changed ? DelveIcons.gppBad : DelveIcons.keyOff,
                title: changed ? l.filesHostKeyTitle : l.filesKeyDeniedTitle,
                body: Text(changed ? l.filesHostKeyBody : l.filesKeyDeniedBody),
                actions: [
                  OutlinedButton(
                    onPressed: () => context.go(Routes.terminal),
                    child: Text(l.filesOpenTerminal),
                  ),
                  FilledButton.tonal(
                    key: const Key('files.retry'),
                    onPressed: () => unawaited(s.retry()),
                    child: Text(l.filesRetry),
                  ),
                ],
              ),
            );
          }
          return PopScope(
            canPop: !s.canGoBack && !_selecting,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_selecting) {
                _endSelection();
              } else {
                s.back();
              }
            },
            child: _browser(context, l),
          );
        },
      ),
    );
  }

  /// Upload and New folder: a folder listed, live, unlocked.
  /// The bar's Upload button: not in selection mode, with the paste bar or
  /// in an empty folder (it has its own Upload button).
  void _offerUpload() {
    final s = _service;
    final on =
        _terminal.ready &&
        _canWrite &&
        (s.entries?.isNotEmpty ?? false) &&
        !_selecting &&
        s.clip == null;
    final actions = ref.read(navActionsProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      actions.set(kFilesBranch, on: on, onPressed: () => unawaited(_upload()));
    });
  }

  bool get _canWrite {
    final s = _service;
    return _terminal.ready &&
        !_terminal.lock.locked &&
        s.phase == FilesPhase.live &&
        s.path != null &&
        s.entries != null &&
        s.listProblem == null;
  }

  Widget _browser(BuildContext context, AppLocalizations l) {
    final s = _service;
    final path = s.path;
    final running = s.runningTransfer;
    final progress = s.transferProgress;
    _syncTick(running != null);
    // the transfers notification's Open (F3b); cleared after the frame (a
    // change during a build would redraw this builder)
    if (_visible && _wanted.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_wanted.value) return;
        _wanted.value = false;
        // the desktop shows the transfers in the list column
        if (!_desktop) _transfers();
      });
    }
    if (_desktop) return _desktopBrowser(context, l);
    // the selection belongs to one folder, and to what is still in it
    if (_selectedIn != path) {
      _selected.clear();
    } else if (s.entries case final list?) {
      final there = {for (final e in list) e.path};
      _selected.removeWhere((p) => !there.contains(p));
    }
    final clip = s.clip;
    return TopLevelPage(
      title: l.navFiles,
      large: true,
      // the path, the places and the list's header stay put: the fade is
      // over the list
      fade: false,
      bar: _selecting ? _selectionBar(context, l) : null,
      actions: [
        if (progress != null)
          TransferChip(
            fraction: running?.fraction,
            label: l.filesTransferChip(progress.$1, progress.$2),
            onTap: _transfers,
          )
        else if (s.transfers.isNotEmpty)
          IconButton(
            key: const Key('files.transfers'),
            tooltip: l.filesTransfers,
            icon: const SymbolIcon(FileIcons.download),
            onPressed: _transfers,
          ),
        Builder(
          builder: (anchor) => IconButton(
            key: const Key('files.menu'),
            tooltip: MaterialLocalizations.of(context).showMenuTooltip,
            icon: const SymbolIcon(DelveIcons.moreVert),
            onPressed: () => unawaited(_menu(anchor)),
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (path != null) Breadcrumb(path: path, onOpen: _open),
          QuickLocations(locations: _quick(l), current: path, onOpen: _open),
          if (s.loading || s.phase == FilesPhase.connecting)
            const LinearProgressIndicator(minHeight: 2)
          else if (s.phase == FilesPhase.offline)
            FilesStateLine(service: s)
          else
            const SizedBox(height: 2),
          if (s.entries != null || s.mountHere != null)
            FilesListHeader(
              text: _selecting ? _selectionText(l) : _headerText(l),
              sortLabel: switch (s.sort) {
                SortKey.name => l.filesSortName,
                SortKey.size => l.filesSortSize,
                SortKey.modified => l.filesSortDate,
              },
              ascending: s.ascending,
              onSort: () => s.sortBy(s.sort),
            ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedOpacity(
                    duration: DelveTokens.short,
                    opacity: s.phase == FilesPhase.offline ? 0.5 : 1,
                    child: IgnorePointer(
                      ignoring: s.phase == FilesPhase.offline,
                      child: UnderBarFade(
                        whenScrolled: true,
                        // H5b-2: a folder's list changes on a shared x
                        // axis (into a folder to the left, back to the
                        // right)
                        child: FolderSwitch(
                          folder: s.path,
                          back: s.wentBack,
                          child: _list(context, l),
                        ),
                      ),
                    ),
                  ),
                ),
                if (clip != null && !_selecting)
                  Positioned(
                    left: 0,
                    right: 0,
                    // its bottom edge 8 above the floating bar (its own
                    // inset is the 8)
                    bottom: math.max(
                      0.0,
                      MediaQuery.paddingOf(context).bottom -
                          FilesTokens.pasteBarInset,
                    ),
                    child: _pasteBar(l, clip),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------ the desktop

  /// J / K and ↓ / ↑ (the shell's list keys) step through the table; Ctrl+R
  /// refreshes the folder.
  void _registerKeys() {
    _keys.register(
      this,
      ListCommands(
        next: () => _step(1),
        previous: () => _step(-1),
        archive: () {},
        undo: () {},
      ),
    );
    _pageKeys.register(
      this,
      PageCommands(refresh: () => unawaited(_service.refresh())),
    );
  }

  /// The selected rows of the folder on screen.
  Set<String> get _picked {
    final there = {
      for (final e in _service.entries ?? const <RemoteEntry>[]) e.path,
    };
    return {
      for (final p in _pick.of(_service.path))
        if (there.contains(p)) p,
    };
  }

  /// The one selected entry (null: none or several).
  RemoteEntry? get _onePicked {
    final items = _selection;
    return items.length == 1 ? items.single : null;
  }

  void _step(int by, {bool extend = false}) {
    final folder = _service.path;
    final entries = _service.entries;
    if (folder == null || entries == null) return;
    final i = ref
        .read(filesPickProvider.notifier)
        .step(folder, entries, by, extend: extend);
    if (i != null) _reveal(i);
  }

  /// Shift+F10: the menu of the cursor row (or the first selected one),
  /// under the row, as a right-click opens it. False: nothing selected.
  bool _menuKey(List<RemoteEntry> entries) {
    final picked = _picked;
    if (picked.isEmpty) return false;
    final cursor = _pick.cursor;
    final on = cursor != null && picked.contains(cursor);
    final i = entries.indexWhere(
      (e) => on ? e.path == cursor : picked.contains(e.path),
    );
    if (i < 0) return false;
    _reveal(i);
    if (!_tableScroll.hasClients) return false;
    final pos = _tableScroll.position;
    final box = pos.context.storageContext.findRenderObject() as RenderBox?;
    if (box == null) return false;
    // the list's top padding is 2
    final y = 2 + (i + 1) * DelveDesktop.filesRow - pos.pixels;
    _rowMenu(entries[i], box.localToGlobal(Offset(16, y)));
    return true;
  }

  /// Scrolls the table so row [i] is in view.
  void _reveal(int i) {
    if (!_tableScroll.hasClients) return;
    final pos = _tableScroll.position;
    final top = i * DelveDesktop.filesRow;
    final bottom = top + DelveDesktop.filesRow;
    if (top < pos.pixels) {
      _tableScroll.jumpTo(top);
    } else if (bottom > pos.pixels + pos.viewportDimension) {
      _tableScroll.jumpTo(
        (bottom - pos.viewportDimension).clamp(0, pos.maxScrollExtent),
      );
    }
  }

  /// A click: this row (Ctrl: in or out, Shift: the range); the same row
  /// again within the double-click time opens it.
  void _clickRow(RemoteEntry e, List<RemoteEntry> entries) {
    final folder = _service.path;
    if (folder == null) return;
    _tableFocus.requestFocus();
    _terminal.lock.keepAlive();
    final picks = ref.read(filesPickProvider.notifier);
    final keys = HardwareKeyboard.instance;
    final now = DateTime.now();
    final again =
        _lastTap == e.path &&
        _lastTapAt != null &&
        now.difference(_lastTapAt!) < kDoubleTapTimeout;
    _lastTap = e.path;
    _lastTapAt = now;
    if (keys.isControlPressed || keys.isMetaPressed) {
      picks.toggle(folder, e.path);
      return;
    }
    if (keys.isShiftPressed) {
      picks.range(folder, entries, e.path);
      return;
    }
    picks.only(folder, e.path);
    if (again) {
      _lastTap = null;
      _openRow(e);
    }
  }

  /// Double click / Enter: a folder opens in the table, a file in the
  /// preview page; anything else stays selected (its Info is in the
  /// inspector).
  void _openRow(RemoteEntry e) {
    if (e.isDir) {
      unawaited(_service.enter(e));
    } else if (previewKindOf(e) != PreviewKind.none) {
      _preview(e);
    }
  }

  /// The table's own keys (with the focus in it): Enter opens, Backspace
  /// goes up, Ctrl+A selects all, Esc clears the selection, Shift+↓ / ↑
  /// widens it.
  KeyEventResult _tableKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final folder = _service.path;
    final entries = _service.entries;
    if (folder == null || entries == null) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final picks = ref.read(filesPickProvider.notifier);
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final one = _onePicked;
      if (one == null) return KeyEventResult.ignored;
      _openRow(one);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace && event is KeyDownEvent) {
      unawaited(_service.up());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyA &&
        (keys.isControlPressed || keys.isMetaPressed)) {
      picks.all(folder, entries);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && _picked.isNotEmpty) {
      picks.clear();
      return KeyEventResult.handled;
    }
    if (keys.isShiftPressed &&
        (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp)) {
      _step(key == LogicalKeyboardKey.arrowDown ? 1 : -1, extend: true);
      return KeyEventResult.handled;
    }
    // the operations (L2c4c2): only once per press
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Shift+F10 / the menu key: the row's menu, as a right-click (L2d2)
    if ((key == LogicalKeyboardKey.f10 && keys.isShiftPressed) ||
        key == LogicalKeyboardKey.contextMenu) {
      return _menuKey(entries)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    final ctrl = keys.isControlPressed || keys.isMetaPressed;
    final items = _selection;
    if (ctrl && !keys.isShiftPressed && key == LogicalKeyboardKey.keyC) {
      if (items.isEmpty) return KeyEventResult.ignored;
      _clip(items, cut: false);
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyX) {
      if (items.isEmpty || !_canWrite) return KeyEventResult.ignored;
      _clip(items, cut: true);
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyV) {
      unawaited(_pasteKey());
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyO) {
      if (_canWrite) unawaited(_upload());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f2) {
      final one = _onePicked;
      if (one == null || !_canWrite) return KeyEventResult.ignored;
      unawaited(_rename(one));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      if (items.isEmpty || !_canWrite) return KeyEventResult.ignored;
      // Shift+Del: past the trash (it asks first)
      unawaited(
        keys.isShiftPressed ? _deleteAllForever(items) : _trashAll(items),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Ctrl+V: the clip (Copy / Move) here; without one, what the desktop's
  /// clipboard holds – files copied in a file manager, or an image – is
  /// uploaded here.
  Future<void> _pasteKey() async {
    final dir = _service.path;
    if (dir == null || !_canWrite) return;
    if (_service.clip != null) {
      if (_service.pasteProblem(dir) == null) await _paste();
      return;
    }
    final content = await ref.read(desktopPasteboardProvider).read();
    if (!mounted) return;
    final picked = pickedOfPaste(content);
    if (picked == null || picked.isEmpty) return;
    await uploadAsking(context, _service, dir, picked);
  }

  /// Files dropped on the folder: uploaded into it (folders are skipped,
  /// and the snackbar says so).
  void _dropped(List<String> paths) {
    final dir = _service.path;
    if (dir == null || !_canWrite) return;
    final l = AppLocalizations.of(context);
    final picked = [for (final p in paths) ?pickedFromPath(p)];
    final skipped = paths.length - picked.length;
    if (skipped > 0) _snack(l.desktopFilesDropSkipped(skipped));
    if (picked.isEmpty) return;
    unawaited(uploadAsking(context, _service, dir, picked));
  }

  /// Right-click: the row (or, on a selected row, the selection) and what
  /// can be done with it – the phone's actions sheet as a menu.
  void _rowMenu(RemoteEntry e, Offset at) {
    final folder = _service.path;
    if (folder == null) return;
    _terminal.lock.keepAlive();
    final l = AppLocalizations.of(context);
    if (!_picked.contains(e.path)) {
      ref.read(filesPickProvider.notifier).only(folder, e.path);
    }
    final items = [
      for (final x in _service.entries ?? const <RemoteEntry>[])
        if (x.path == e.path ||
            (_picked.contains(e.path) && _picked.contains(x.path)))
          x,
    ];
    DesktopMenuItem item(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool destructive = false,
    }) => DesktopMenuItem(
      key: Key('files.act.$key'),
      icon: icon,
      label: label,
      onSelected: onTap,
      destructive: destructive,
    );
    final List<DesktopMenuItem> menu;
    if (items.length > 1) {
      final trashable = items.any(_service.canTrash);
      menu = [
        item(
          'download',
          FileIcons.download,
          l.filesActDownload,
          () => _downloadAll(items),
        ),
        item(
          'copy',
          FileIcons.copy,
          l.filesActCopy,
          () => _clip(items, cut: false),
        ),
        item(
          'move',
          FileIcons.move,
          l.filesActMove,
          () => _clip(items, cut: true),
        ),
        item(
          'copyPath',
          FileIcons.copyPath,
          l.filesCopyPaths,
          () => unawaited(_copyPaths(items)),
        ),
        item(
          trashable ? 'trash' : 'deleteForever',
          trashable ? FileIcons.trash : FileIcons.deleteForever,
          trashable ? l.filesActTrash : l.filesActDeleteForever,
          () => unawaited(_trashAll(items)),
          destructive: true,
        ),
      ];
    } else {
      final size = e.size;
      final editable =
          previewKindOf(e) == PreviewKind.text &&
          !e.isDir &&
          !(size != null && size > kEditMax) &&
          listingWritable(e, _service.user);
      menu = [
        if (e.isDir)
          item('open', FileIcons.folderOpen, l.filesActOpen, () {
            unawaited(_service.enter(e));
          }),
        if (previewKindOf(e) != PreviewKind.none)
          item(
            'preview',
            FileIcons.preview,
            l.filesActPreview,
            () => _preview(e),
          ),
        if (editable)
          item(
            'edit',
            FileIcons.edit,
            l.editorEdit,
            () => _preview(e, edit: true),
          ),
        if (e.kind != EntryKind.other)
          item(
            'download',
            FileIcons.download,
            l.filesActDownload,
            () => _download(e),
          ),
        if (e.isLink && !e.linkBroken)
          item('target', FileIcons.goTo, l.filesActGoToTarget, () {
            final target = normalizePath(e.link!, from: parentPath(e.path));
            _open(e.isDir ? target : parentPath(target));
          }),
        item(
          'rename',
          FileIcons.rename,
          l.filesRename,
          () => unawaited(_rename(e)),
        ),
        item(
          'copy',
          FileIcons.copy,
          l.filesActCopy,
          () => _clip([e], cut: false),
        ),
        item(
          'move',
          FileIcons.move,
          l.filesActMove,
          () => _clip([e], cut: true),
        ),
        item(
          'copyPath',
          FileIcons.copyPath,
          l.filesActCopyPath,
          () => unawaited(_copyPath(e)),
        ),
        if (_service.canTrash(e))
          item(
            'trash',
            FileIcons.trash,
            l.filesActTrash,
            () => unawaited(_toTrash(e)),
            destructive: true,
          )
        else
          item(
            'deleteForever',
            FileIcons.deleteForever,
            l.filesActDeleteForever,
            () => unawaited(_deleteForever(e)),
            destructive: true,
          ),
      ];
    }
    unawaited(showDesktopMenu(context, at, menu));
  }

  /// The size column: a file's size, a folder's item count.
  String _sizeCell(AppLocalizations l, RemoteEntry e) {
    if (e.isLink && e.linkBroken) return '';
    if (e.isDir) {
      final n = _service.countOf(e);
      return n == null ? '' : itemsText(l, n);
    }
    return e.size == null ? '' : sizeText(e.size!);
  }

  /// The folder on the desktop (27W-13): the breadcrumb header with Upload,
  /// New folder, refresh, the menu and the inspector toggle; the table; a
  /// foot line with the folder's (or the selection's) count.
  Widget _desktopBrowser(BuildContext context, AppLocalizations l) {
    final s = _service;
    final path = s.path;
    final clip = s.clip;
    final cs = context.colors;
    final picked = _picked;
    Widget button(String key, IconData icon, String tip, VoidCallback? onTap) =>
        IconButton(
          key: Key('files.$key'),
          tooltip: tip,
          onPressed: onTap,
          icon: SymbolIcon(icon, size: DelveDesktop.iconButtonIcon),
        );
    return Scaffold(
      backgroundColor: cs.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: DelveDesktop.paneHeader,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: path == null
                        ? const SizedBox.shrink()
                        : Breadcrumb(path: path, onOpen: _open),
                  ),
                  button(
                    'upload',
                    FileIcons.upload,
                    l.filesUpload,
                    _canWrite ? () => unawaited(_upload()) : null,
                  ),
                  button(
                    'newFolder',
                    FileIcons.newFolder,
                    l.filesNewFolder,
                    _canWrite ? () => unawaited(_newFolder()) : null,
                  ),
                  DesktopRefreshButton(
                    buttonKey: const Key('files.refresh'),
                    onPressed: () => unawaited(s.refresh()),
                  ),
                  Builder(
                    builder: (anchor) => button(
                      'menu',
                      DelveIcons.moreVert,
                      MaterialLocalizations.of(context).showMenuTooltip,
                      () => unawaited(_menu(anchor)),
                    ),
                  ),
                  const InspectorToggle(),
                ],
              ),
            ),
          ),
          if (s.loading || s.phase == FilesPhase.connecting)
            const LinearProgressIndicator(minHeight: 2)
          else if (s.phase == FilesPhase.offline)
            FilesStateLine(service: s)
          else
            const SizedBox(height: 2),
          Expanded(
            // files from the desktop's file manager: uploaded here
            child: DesktopDropZone(
              enabled: _canWrite,
              title: path == null
                  ? null
                  : l.desktopFilesDropTo(_folderName(path)),
              hint: path == null ? null : tildePath(path, s.home),
              onPaths: _dropped,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedOpacity(
                      duration: DelveTokens.short,
                      opacity: s.phase == FilesPhase.offline ? 0.5 : 1,
                      child: IgnorePointer(
                        ignoring: s.phase == FilesPhase.offline,
                        child: _list(context, l),
                      ),
                    ),
                  ),
                  if (clip != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      // the phone's bar, kept to a readable width
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: DelveDesktop.filesPasteBarMax,
                          ),
                          child: _pasteBar(l, clip),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (s.entries != null || s.mountHere != null)
            Container(
              height: DelveDesktop.filesFoot,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                picked.isEmpty ? _headerText(l) : _selectionText(l),
                key: const Key('files.foot'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DelveDesktopText.meta.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The folder as a table (27W-13): header 30, rows 32; the focus in it
  /// for the keys ([_tableKey]).
  Widget _table(
    BuildContext context,
    AppLocalizations l,
    List<RemoteEntry> entries,
  ) {
    final s = _service;
    final now = DateTime.now();
    final picked = _picked;
    return Focus(
      focusNode: _tableFocus,
      onKeyEvent: (_, event) => _tableKey(event),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilesTableHeader(
            sort: s.sort,
            ascending: s.ascending,
            onSort: s.sortBy,
          ),
          Expanded(
            // a new scroll position (at the top) for each folder
            child: KeyedSubtree(
              key: ValueKey(s.path),
              child: Scrollbar(
                controller: _tableScroll,
                child: ListView.builder(
                  key: const Key('files.table'),
                  controller: _tableScroll,
                  // room under the last row for the paste bar
                  padding: const EdgeInsets.only(top: 2, bottom: 72),
                  itemCount: entries.length,
                  itemExtent: DelveDesktop.filesRow,
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    return FilesTableRow(
                      entry: e,
                      size: _sizeCell(l, e),
                      modified: e.modified == null
                          ? ''
                          : fileTime(e.modified!, now),
                      selected: picked.contains(e.path),
                      locked:
                          e.isDir && s.countKnown(e) && s.countOf(e) == null,
                      onTap: () => _clickRow(e, entries),
                      onMenu: (at) => _rowMenu(e, at),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pasteBar(AppLocalizations l, FilesClip clip) {
    final s = _service;
    final dir = s.path;
    final n = clip.items.length;
    final problem = dir == null ? null : s.pasteProblem(dir);
    final ready = dir != null && problem == null && _canWrite;
    return PasteBar(
      cut: clip.cut,
      title: clip.cut ? l.filesPasteMoveTitle(n) : l.filesPasteCopyTitle(n),
      detail: switch (problem) {
        PasteProblem.sameFolder => l.filesPasteSameFolder,
        PasteProblem.intoItself => l.filesPasteIntoItself,
        null => l.filesPasteFrom(tildePath(clip.from, s.home)),
      },
      problem: problem != null,
      onCancel: s.clearClip,
      onPaste: ready ? () => unawaited(_paste()) : null,
    );
  }

  /// "3 of 7 selected · 18.4 MB".
  String _selectionText(AppLocalizations l) {
    final items = _selection;
    final size = _filesSize(items);
    return [
      l.filesSelectedOf(items.length, _service.entries?.length ?? 0),
      if (size > 0) sizeText(size),
    ].join(' · ');
  }

  /// 23d: × · "3 selected" · Download · Copy · Move · Trash · ⋮. 16 above and
  /// 8 below, as the title row it stands in for ([TopLevelPage.bar]): the
  /// header keeps its 72 dp and its buttons stay where the title row's were.
  Widget _selectionBar(BuildContext context, AppLocalizations l) {
    final items = _selection;
    final trashable = items.any(_service.canTrash);
    Widget act(String key, IconData icon, String tip, VoidCallback onTap) =>
        IconButton(
          key: Key('files.select.$key'),
          tooltip: tip,
          icon: SymbolIcon(icon),
          onPressed: _canWrite ? onTap : null,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space1,
        DelveTokens.space4,
        DelveTokens.space1,
        DelveTokens.space2,
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('files.select.close'),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const SymbolIcon(FileIcons.close),
            onPressed: _endSelection,
          ),
          const SizedBox(width: DelveTokens.space1),
          Expanded(
            child: Text(
              l.filesSelected(items.length),
              key: const Key('files.select.count'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleLarge!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          act(
            'download',
            FileIcons.download,
            l.filesActDownload,
            () => _downloadAll(items),
          ),
          act('copy', FileIcons.copy, l.filesActCopy, () {
            _clip(items, cut: false);
          }),
          act('move', FileIcons.move, l.filesActMove, () {
            _clip(items, cut: true);
          }),
          act(
            'trash',
            trashable ? FileIcons.trash : FileIcons.deleteForever,
            trashable ? l.filesActTrash : l.filesActDeleteForever,
            () => unawaited(_trashAll(items)),
          ),
          PopupMenuButton<String>(
            key: const Key('files.select.menu'),
            tooltip: MaterialLocalizations.of(context).showMenuTooltip,
            icon: const SymbolIcon(DelveIcons.moreVert),
            onSelected: (v) {
              switch (v) {
                case 'all':
                  _selectAll();
                case 'paths':
                  unawaited(_copyPaths(items));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const Key('files.select.all'),
                value: 'all',
                child: Text(l.filesSelectAll),
              ),
              PopupMenuItem(
                key: const Key('files.select.paths'),
                value: 'paths',
                child: Text(l.filesCopyPaths),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Redraws once a second while a transfer runs (its speed).
  void _syncTick(bool running) {
    if (running && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  Widget _list(BuildContext context, AppLocalizations l) {
    final s = _service;
    final problem = s.listProblem;
    if (problem != null) return _problem(context, l, problem);
    final entries = s.entries;
    if (entries == null) {
      if (!s.loading && s.phase != FilesPhase.connecting) {
        return const SizedBox.shrink();
      }
      return ListView.builder(
        key: const Key('files.loading'),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 8,
        itemBuilder: (_, _) => const SkeletonPulse(child: _SkeletonRow()),
      );
    }
    if (entries.isEmpty) {
      return FilesMessage(
        key: const Key('files.empty'),
        icon: FileIcons.folderOpen,
        title: l.filesEmptyTitle,
        body: s.hiddenCount > 0 && !s.showHidden
            ? Text(l.filesEmptyHidden(s.hiddenCount))
            : null,
        actions: [
          if (s.hiddenCount > 0 && !s.showHidden)
            OutlinedButton(
              onPressed: () => s.setShowHidden(show: true),
              child: Text(l.filesMenuHidden),
            ),
          OutlinedButton.icon(
            key: const Key('files.empty.newFolder'),
            onPressed: () => unawaited(_newFolder()),
            icon: const SymbolIcon(FileIcons.newFolder, size: 18),
            label: Text(l.filesNewFolder),
          ),
          FilledButton.icon(
            key: const Key('files.empty.upload'),
            onPressed: () => unawaited(_upload()),
            icon: const SymbolIcon(FileIcons.upload, size: 18),
            label: Text(l.filesUpload),
          ),
        ],
      );
    }
    if (_desktop) return _table(context, l, entries);
    final now = DateTime.now();
    // a new scroll position (at the top) for each folder
    return KeyedSubtree(
      key: ValueKey(s.path),
      child: DelveRefresh(
        onRefresh: s.refresh,
        items: () => [
          for (final e in s.entries ?? const <RemoteEntry>[]) e.path,
        ],
        child: Scrollbar(
          interactive: true,
          // H3: while rows leave for the trash the list follows them frame
          // by frame (always here: the list keeps its scroll position)
          child: AnimatedBuilder(
            animation: Listenable.merge([for (final x in _leaves) x.run]),
            builder: (context, _) {
              final shown = _shown(s.path, entries);
              final leaving = _leaves.isNotEmpty;
              return ListView.builder(
                key: const Key('files.list'),
                // clear of the floating bar, and of the paste bar over it
                padding: EdgeInsets.only(
                  bottom:
                      MediaQuery.paddingOf(context).bottom +
                      (s.clip != null && !_selecting
                          ? FilesTokens.pasteBar + FilesTokens.pasteBarInset
                          : 0),
                ),
                itemCount: shown.length,
                itemExtent: leaving ? null : FilesTokens.row,
                itemExtentBuilder: leaving
                    ? (i, _) => i >= shown.length
                          ? null
                          : FilesTokens.row *
                                (_leavingOf(shown[i].path)?.room ?? 1)
                    : null,
                itemBuilder: (context, i) {
                  final e = shown[i];
                  final meta = _meta(l, e, now);
                  final locked =
                      e.isDir && s.countKnown(e) && s.countOf(e) == null;
                  // H5-0d: the lab's probe (a row of the list)
                  final row = CostProbe(
                    label: 'files.row',
                    child: FileRow(
                      entry: e,
                      meta: meta,
                      mono: e.isLink,
                      locked: locked,
                      selecting: _selecting,
                      selected: _selected.contains(e.path),
                      popIn: _popIn == e.path,
                      onTap: () => _tapRow(e),
                      onMenu: () => _actions(e),
                      onLongPress: () => _toggle(e),
                    ),
                  );
                  final going = _leavingOf(e.path);
                  if (going == null) return row;
                  // its room closed (a finder would still see a 0 high row)
                  if (going.room <= 0) return const SizedBox.shrink();
                  // slides out to the left and fades; its room closes
                  // under it (the row keeps its own height, clipped)
                  return IgnorePointer(
                    key: Key('files.leaving.${e.name}'),
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: FilesTokens.row,
                        maxHeight: FilesTokens.row,
                        child: FractionalTranslation(
                          translation: Offset(-going.out, 0),
                          child: Opacity(opacity: 1 - going.out, child: row),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _problem(BuildContext context, AppLocalizations l, ListProblem p) {
    final home = _service.home;
    switch (p.failure) {
      case FsFailure.denied:
        final e = p.entry;
        return FilesMessage(
          key: const Key('files.denied'),
          icon: FileIcons.lock,
          filledIcon: true,
          title: l.filesDeniedTitle,
          body: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: p.path,
                  style: DelveText.mono.copyWith(
                    color: context.colors.onSurface,
                  ),
                ),
                TextSpan(
                  text: e?.owner != null && e?.modeText != null
                      ? l.filesDeniedOwned(e!.owner!, e.modeText!)
                      : l.filesDeniedPlain,
                ),
              ],
            ),
          ),
          actions: [
            FilledButton.tonal(
              key: const Key('files.goRoot'),
              onPressed: () => _open('/'),
              child: Text(l.filesGoRoot),
            ),
            if (home != null)
              OutlinedButton(
                onPressed: () => _open(home),
                child: Text(l.filesGoHome),
              ),
          ],
        );
      case FsFailure.notFound || FsFailure.notADirectory:
        return FilesMessage(
          key: const Key('files.notFound'),
          icon: FileIcons.notFound,
          title: l.filesNotFoundTitle,
          body: Text(p.path, style: DelveText.mono),
          actions: [
            if (home != null)
              FilledButton.tonal(
                onPressed: () => _open(home),
                child: Text(l.filesGoHome),
              ),
          ],
        );
      case FsFailure.unreachable ||
          FsFailure.other ||
          FsFailure.exists ||
          FsFailure.crossDevice:
        return FilesMessage(
          key: const Key('files.error'),
          icon: DelveIcons.error,
          title: l.filesErrorTitle,
          body: Text(p.detail),
          actions: [
            FilledButton.tonal(
              onPressed: () => unawaited(_service.refresh()),
              child: Text(l.filesRetry),
            ),
          ],
        );
    }
  }
}

/// Offline: "Reconnecting · attempt 2 · next in 4 s" with Retry (the
/// terminal's language, 22c).
class FilesStateLine extends StatelessWidget {
  const FilesStateLine({super.key, required this.service});

  final FilesService service;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.status(StatusKind.warn);
    final next = service.nextAttemptAt;
    return Material(
      key: const Key('files.offline'),
      color: c.bg,
      child: InkWell(
        onTap: () => unawaited(service.retry()),
        child: SizedBox(
          height: DelveTokens.terminalStateLine,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
            child: Row(
              children: [
                SymbolIcon(
                  DelveIcons.sync,
                  size: DelveTokens.iconSm,
                  color: c.fg,
                ),
                const SizedBox(width: DelveTokens.space2),
                Expanded(
                  child: Text(
                    l.filesReconnecting(service.attempt),
                    style: context.text.labelMedium!.copyWith(color: c.fg),
                  ),
                ),
                if (next != null)
                  _NextIn(at: next)
                else
                  Text(
                    l.filesRetry,
                    style: context.text.labelMedium!.copyWith(color: c.fg),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NextIn extends StatefulWidget {
  const _NextIn({required this.at});

  final DateTime at;

  @override
  State<_NextIn> createState() => _NextInState();
}

class _NextInState extends State<_NextIn> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.at.difference(DateTime.now()).inSeconds + 1;
    return Text(
      AppLocalizations.of(context).filesNextIn(s < 1 ? 1 : s),
      style: DelveText.monoSmall.copyWith(
        color: context.status(StatusKind.warn).fg,
      ),
    );
  }
}

/// A trash on its way (H3): its rows slide out to the left over the first
/// part of [length] and their room closes over the rest. [ghosts]: each
/// row's place on the list as it began – where it shows while it slides,
/// after the folder no longer has it; done, a row still in the folder stays
/// hidden until the folder lets it go.
class _Leave {
  _Leave(this.dir, this.run, this.ghosts);

  /// The folder it is in.
  final String dir;
  final AnimationController run;
  final Map<String, (int, RemoteEntry)> ghosts;

  static const Duration length = Duration(milliseconds: 450);
  static const Curve slide = Interval(0, 0.45, curve: Curves.easeInCubic);
  static const Curve close = Interval(0.4, 1, curve: Curves.easeInOutCubic);
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: FilesTokens.row,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: DelveTokens.space4),
      child: Row(
        children: [
          SkeletonBlock(width: FilesTokens.tile, height: FilesTokens.tile),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBlock(width: 160, height: 12),
                SizedBox(height: 6),
                SkeletonBlock(width: 96, height: 10, strong: false),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The shared 15-min lock: nothing of the folder is drawn.
class _Locked extends StatelessWidget {
  const _Locked({
    required this.busy,
    required this.problem,
    required this.onUnlock,
  });

  final bool busy;
  final String? problem;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FilesMessage(
      key: const Key('files.locked'),
      icon: DelveIcons.fingerprint,
      title: l.filesLockTitle,
      body: Column(
        children: [
          Text(l.filesLockBody),
          if (problem != null) ...[
            const SizedBox(height: DelveTokens.space3),
            Text(
              problem!,
              style: context.text.bodySmall!.copyWith(
                color: context.delve.alertFg,
              ),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton.tonalIcon(
          key: const Key('files.unlock'),
          onPressed: busy ? null : onUnlock,
          icon: const SymbolIcon(
            DelveIcons.fingerprint,
            size: DelveTokens.iconMd,
          ),
          label: Text(l.termUnlock),
        ),
      ],
    );
  }
}

/// 23g: the downloads, running and finished.
class _TransfersSheet extends StatelessWidget {
  const _TransfersSheet({required this.service, required this.onOpen});

  final FilesService service;
  final ValueChanged<Transfer> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final list = service.transfers.reversed.toList();
        final active = list.where((t) => t.active).length;
        final done = list.where((t) => t.state == TransferState.done).length;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.filesTransfers,
                              style: context.text.titleLarge,
                            ),
                            Text(
                              l.filesTransfersSummary(active, done),
                              style: context.text.labelMedium!.copyWith(
                                color: context.delve.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (list.any((t) => !t.active))
                        TextButton(
                          key: const Key('files.clearFinished'),
                          onPressed: service.clearFinished,
                          child: Text(l.filesClearFinished),
                        ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final t in list)
                        TransferRow(
                          key: Key('files.transfer.${t.id}'),
                          transfer: t,
                          now: DateTime.now(),
                          onCancel: () => service.cancel(t),
                          onOpen: () => onOpen(t),
                          onRetry: () => service.retryTransfer(t),
                          home: service.home,
                          downloads: service.downloadFolder,
                        ),
                    ],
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
