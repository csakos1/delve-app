import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../files/device_files.dart';
import '../../files/files_service.dart';
import '../../files/remote_fs.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'hold_press.dart';
import 'page_scaffolds.dart';

/// Design 23 sizes (delve_tokens.json → files).
abstract final class FilesTokens {
  static const double row = 56;
  static const double tile = 40;
  static const double tileRadius = 10;
  static const double badge = 18;
  static const double badgeIcon = 12;
  static const double breadcrumb = 48;
  static const double quickRow = 48;
  static const double quickChip = 32;
  static const double quickChipRadius = 8;
  static const double listHeader = 32;
  static const double transferChip = 32;
  static const double transferBar = 4;
  static const double previewGutter = 34;

  // the editor (23n, files.editor.sizes)
  static const double editorSave = 40;
  static const double editorSaveRadius = 12;
  static const double editorSaveIcon = 18;
  static const double dirtyDot = 8;
  static const double dirtyDotGap = 6;
  static const double editorStatusRow = 32;
  static const double editorStatusIcon = 14;
  static const double editorWellInset = 8;
  static const double editorGutterPadding = 10;
  static const double editorChangedBar = 2;
  static const double editorCaret = 2;
  static const double editorKeyRow = 48;
  static const double editorKeyPill = 32;
  static const double editorLineHeight = 20 / 13;

  // F3 (23d, 23e)
  static const double check = 18;
  static const double checkRadius = 3;
  static const double checkIcon = 16;
  static const double pasteBar = 64;
  static const double pasteBarRadius = 16;
  static const double pasteBarInset = 8;
}

abstract final class FileIcons {
  static const IconData folder = Symbols.folder_rounded;
  static const IconData folderOpen = Symbols.folder_open_rounded;
  static const IconData pdf = Symbols.picture_as_pdf_rounded;
  static const IconData image = Symbols.image_rounded;
  static const IconData text = Symbols.description_rounded;
  static const IconData code = Symbols.code_rounded;
  static const IconData structured = Symbols.data_object_rounded;
  static const IconData archive = Symbols.folder_zip_rounded;
  static const IconData executable = Symbols.terminal_rounded;
  static const IconData video = Symbols.video_file_rounded;
  static const IconData audio = Symbols.audio_file_rounded;
  static const IconData other = Symbols.draft_rounded;
  static const IconData link = Symbols.link_rounded;
  static const IconData lock = Symbols.lock_rounded;
  static const IconData home = Symbols.home_rounded;
  static const IconData root = Symbols.hard_drive_rounded;
  static const IconData download = Symbols.download_rounded;
  static const IconData documents = Symbols.description_rounded;
  static const IconData preview = Symbols.visibility_rounded;
  static const IconData copyPath = Symbols.content_copy_rounded;
  static const IconData goTo = Symbols.subdirectory_arrow_right_rounded;
  static const IconData chevron = Symbols.chevron_right_rounded;
  static const IconData arrowUp = Symbols.arrow_upward_rounded;
  static const IconData arrowDown = Symbols.arrow_downward_rounded;
  static const IconData ellipsis = Symbols.more_horiz_rounded;
  static const IconData close = Symbols.close_rounded;
  static const IconData done = Symbols.check_circle_rounded;
  static const IconData failed = Symbols.error_rounded;
  static const IconData queued = Symbols.schedule_rounded;
  static const IconData cancelled = Symbols.block_rounded;
  static const IconData notFound = Symbols.search_off_rounded;
  static const IconData numbers = Symbols.format_list_numbered_rounded;
  static const IconData radioOn = Symbols.radio_button_checked_rounded;
  static const IconData radioOff = Symbols.radio_button_unchecked_rounded;
  static const IconData upload = Symbols.upload_rounded;
  static const IconData newFolder = Symbols.create_new_folder_rounded;
  static const IconData rename = Symbols.drive_file_rename_outline_rounded;
  static const IconData trash = Symbols.delete_rounded;
  static const IconData restore = Symbols.restore_from_trash_rounded;
  static const IconData deleteForever = Symbols.delete_forever_rounded;
  static const IconData saveToDesktop = Symbols.drive_folder_upload_rounded;
  static const IconData conflict = Symbols.file_copy_rounded;
  static const IconData skip = Symbols.redo_rounded;
  static const IconData replace = Symbols.find_replace_rounded;
  static const IconData keepBoth = Symbols.library_add_rounded;

  // F3
  static const IconData copy = Symbols.content_copy_rounded;
  static const IconData move = Symbols.content_cut_rounded;
  static const IconData paste = Symbols.content_paste_rounded;
  static const IconData check = Symbols.check_rounded;
  static const IconData selectAll = Symbols.select_all_rounded;

  // the editor (23n)
  static const IconData edit = Symbols.edit_rounded;
  static const IconData save = Symbols.save_rounded;
  static const IconData undo = Symbols.undo_rounded;
  static const IconData redo = Symbols.redo_rounded;
  static const IconData editConflict = Symbols.sync_problem_rounded;
  static const IconData overwrite = Symbols.upload_file_rounded;
  static const IconData reload = Symbols.refresh_rounded;
  static const IconData discard = Symbols.edit_off_rounded;
  static const IconData saveCopy = Symbols.save_as_rounded;
  static const IconData wrap = Symbols.wrap_text_rounded;
  static const IconData find = Symbols.search_rounded;
  static const IconData saving = Symbols.progress_activity_rounded;
  static const IconData left = Symbols.arrow_back_rounded;
  static const IconData right = Symbols.arrow_forward_rounded;
  static const IconData up = Symbols.arrow_upward_rounded;
  static const IconData down = Symbols.arrow_downward_rounded;
  static const IconData copyAll = Symbols.content_copy_rounded;
}

IconData fileIcon(FileType t) => switch (t) {
  FileType.folder => FileIcons.folder,
  FileType.pdf => FileIcons.pdf,
  FileType.image => FileIcons.image,
  FileType.text => FileIcons.text,
  FileType.code => FileIcons.code,
  FileType.structured => FileIcons.structured,
  FileType.archive => FileIcons.archive,
  FileType.executable => FileIcons.executable,
  FileType.video => FileIcons.video,
  FileType.audio => FileIcons.audio,
  FileType.other => FileIcons.other,
};

/// `2 Nov 22:30` this year, `2 Nov 2025` before.
String fileTime(DateTime at, DateTime now) {
  final a = at.toLocal();
  return a.year == now.toLocal().year
      ? DateFormat('d MMM HH:mm').format(a)
      : DateFormat('d MMM y').format(a);
}

/// `4,703 items`.
String itemsText(AppLocalizations l, int n) => l.filesItems(n, tokenCount(n));

/// The [ContainerSource] id of [path]'s icon tile in the Files list
/// (H5a-8): its preview grows out of it.
String fileSource(String path) => 'file:$path';

/// 40 dp tile with the type icon and a link / lock badge.
class FileTile extends StatelessWidget {
  const FileTile({
    super.key,
    required this.entry,
    this.locked = false,
    this.source = false,
  });

  final RemoteEntry entry;
  final bool locked;

  /// The Files list's row (H5a-8, DS M6 · A): the tile is the
  /// [ContainerSource] its preview grows out of ([fileSource]), its icon
  /// grows with the window ([ContainerGlyph]).
  final bool source;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final type = fileTypeOf(entry);
    final badge = locked
        ? FileIcons.lock
        : entry.isLink
        ? FileIcons.link
        : null;
    final icon = SymbolIcon(
      fileIcon(type),
      filled: type == FileType.folder,
      color: entry.hidden ? context.delve.textMuted : cs.onSurfaceVariant,
    );
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(FilesTokens.tileRadius),
      ),
      child: Center(child: source ? ContainerGlyph(child: icon) : icon),
    );
    return SizedBox(
      width: FilesTokens.tile,
      height: FilesTokens.tile,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: source
                ? ContainerSource(
                    id: fileSource(entry.path),
                    radius: FilesTokens.tileRadius,
                    color: cs.surfaceContainer,
                    child: tile,
                  )
                : tile,
          ),
          if (badge != null)
            Positioned(
              right: -5,
              bottom: -5,
              child: Container(
                width: FilesTokens.badge + 4,
                height: FilesTokens.badge + 4,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 2),
                ),
                child: Center(
                  child: SymbolIcon(
                    badge,
                    size: FilesTokens.badgeIcon,
                    filled: true,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 56 dp row: tile, name (one line, middle ellipsis), one meta line, ⋮.
/// In selection mode (23d): a checkbox before the tile, no ⋮, selected
/// rows on accent-container.
class FileRow extends StatelessWidget {
  const FileRow({
    super.key,
    required this.entry,
    required this.meta,
    required this.onTap,
    required this.onMenu,
    this.onLongPress,
    this.locked = false,
    this.mono = false,
    this.selecting = false,
    this.selected = false,
    this.popIn = false,
  });

  final RemoteEntry entry;

  /// The meta line (size and date, item count, link target, permission).
  final String meta;

  /// The meta line is a path (link target): mono.
  final bool mono;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  /// Long press (selection mode starts with this row); null: the menu.
  /// It charges and fires at 450 ms ([HoldPress], H3).
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  /// Its check pops in as it is built (the row that began a selection).
  final bool popIn;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final dim = entry.hidden || locked;
    final row = Material(
      color: selected ? cs.primaryContainer : Colors.transparent,
      child: InkWell(
        key: Key('files.row.${entry.name}'),
        onTap: onTap,
        onLongPress: onLongPress == null ? onMenu : null,
        child: SizedBox(
          height: FilesTokens.row,
          child: Padding(
            padding: EdgeInsets.only(
              left: DelveTokens.space4,
              right: selecting ? DelveTokens.space4 : 4,
            ),
            child: Row(
              children: [
                if (selecting) ...[
                  SelectBox(
                    key: Key('files.check.${entry.name}'),
                    on: selected,
                    popIn: popIn,
                  ),
                  const SizedBox(width: 14),
                ],
                FileTile(entry: entry, locked: locked, source: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MiddleEllipsis(
                        entry.name,
                        style: context.text.bodyMedium!.copyWith(
                          color: dim ? cs.onSurfaceVariant : cs.onSurface,
                        ),
                      ),
                      Row(
                        children: [
                          if (entry.isLink) ...[
                            SymbolIcon(FileIcons.link, size: 14, color: muted),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mono
                                  ? DelveText.monoSmall.copyWith(color: muted)
                                  : context.text.labelMedium!.copyWith(
                                      color: muted,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!selecting)
                  IconButton(
                    key: Key('files.menu.${entry.name}'),
                    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                    icon: const SymbolIcon(Symbols.more_vert_rounded),
                    onPressed: onMenu,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // H3: the row gives as the hold charges; at 450 ms it fires
    return onLongPress == null
        ? row
        : HoldPress(
            key: Key('files.hold.${entry.name}'),
            onFire: onLongPress,
            child: row,
          );
  }
}

/// 18 dp checkbox (23d): radius 3, 2 dp outline; on = signal fill and a
/// check on-signal.
class SelectBox extends StatefulWidget {
  const SelectBox({super.key, required this.on, this.popIn = false});

  final bool on;

  /// It pops in as it is built (when [on]): the row that began a selection.
  final bool popIn;

  /// Where a pop starts (H3: the check pops out on the bouncy spring).
  static const double popFrom = 0.6;

  @override
  State<SelectBox> createState() => _SelectBoxState();
}

class _SelectBoxState extends State<SelectBox>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _pop;
  bool _decided = false;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // first build only: reduced motion is read here, not in initState
    if (_decided) return;
    _decided = true;
    if (widget.on && widget.popIn) _popOut();
  }

  @override
  void didUpdateWidget(SelectBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on && !oldWidget.on) _popOut();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _popOut() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _pop.animateWith(
      SpringSimulation(
        DelveMotion.bouncy,
        SelectBox.popFrom,
        1,
        0,
        snapToEnd: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final on = widget.on;
    return Semantics(
      checked: on,
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, child) =>
            Transform.scale(scale: _pop.value, child: child),
        child: AnimatedContainer(
          duration: DelveTokens.short,
          width: FilesTokens.check,
          height: FilesTokens.check,
          decoration: BoxDecoration(
            color: on ? context.delve.signal : Colors.transparent,
            borderRadius: BorderRadius.circular(FilesTokens.checkRadius),
            border: on ? null : Border.all(color: cs.outline, width: 2),
          ),
          child: on
              ? SymbolIcon(
                  FileIcons.check,
                  size: FilesTokens.checkIcon,
                  color: context.delve.onSignal,
                )
              : null,
        ),
      ),
    );
  }
}

/// 23e: after Copy / Move – "Copy 3 items here" with the source folder,
/// Cancel and Paste (off where it can't go, with the reason instead of the
/// source).
class PasteBar extends StatelessWidget {
  const PasteBar({
    super.key,
    required this.cut,
    required this.title,
    required this.detail,
    required this.onCancel,
    required this.onPaste,
    this.problem = false,
  });

  final bool cut;
  final String title;

  /// The source folder (mono), or why Paste is off here.
  final String detail;

  /// [detail] is a reason, not a path.
  final bool problem;
  final VoidCallback onCancel;

  /// Null: Paste is off.
  final VoidCallback? onPaste;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(FilesTokens.pasteBarInset),
      child: Material(
        key: const Key('files.pasteBar'),
        color: cs.surfaceContainerHigh,
        elevation: 1,
        shadowColor: Colors.black,
        borderRadius: BorderRadius.circular(FilesTokens.pasteBarRadius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FilesTokens.pasteBar),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DelveTokens.space4,
              DelveTokens.space2,
              DelveTokens.space2,
              DelveTokens.space2,
            ),
            child: Row(
              children: [
                SymbolIcon(
                  cut ? FileIcons.move : FileIcons.copy,
                  size: 22,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: DelveTokens.space3),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        key: const Key('files.pasteBar.title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall,
                      ),
                      Text(
                        detail,
                        key: const Key('files.pasteBar.detail'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: problem
                            ? context.text.labelMedium!.copyWith(
                                color: d.warnFg,
                              )
                            : DelveText.monoSmall.copyWith(color: d.textMuted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const Key('files.pasteBar.cancel'),
                  onPressed: onCancel,
                  child: Text(l.cancel),
                ),
                const SizedBox(width: DelveTokens.space1),
                FilledButton.icon(
                  key: const Key('files.pasteBar.paste'),
                  onPressed: onPaste,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: DelveTokens.space4,
                    ),
                  ),
                  icon: const SymbolIcon(FileIcons.paste, size: 18),
                  label: Text(l.filesPaste),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of text cut in the middle (`delve-backend-…-2026.log`), so the
/// end of a long name (its extension, a number) stays visible.
class MiddleEllipsis extends StatelessWidget {
  const MiddleEllipsis(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context);
      bool fits(String s) {
        final p = TextPainter(
          text: TextSpan(text: s, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: scale,
        )..layout();
        final ok = p.width <= box.maxWidth;
        p.dispose();
        return ok;
      }

      var shown = text;
      if (box.maxWidth.isFinite && !fits(text)) {
        // binary search on how many characters each side keeps
        var lo = 1;
        var hi = text.length ~/ 2;
        var best = '${text.substring(0, 1)}…';
        while (lo <= hi) {
          final mid = (lo + hi) ~/ 2;
          final s =
              '${text.substring(0, mid)}…${text.substring(text.length - mid)}';
          if (fits(s)) {
            best = s;
            lo = mid + 1;
          } else {
            hi = mid - 1;
          }
        }
        shown = best;
      }
      return Text(
        shown,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: style,
        semanticsLabel: text,
      );
    },
  );
}

/// 48 dp breadcrumb: mono segments with chevrons, scrolled to the end;
/// the start collapses to `…` (a menu of the hidden ancestors).
class Breadcrumb extends StatefulWidget {
  const Breadcrumb({super.key, required this.path, required this.onOpen});

  final String path;
  final ValueChanged<String> onOpen;

  @override
  State<Breadcrumb> createState() => _BreadcrumbState();
}

class _BreadcrumbState extends State<Breadcrumb> {
  final _scroll = ScrollController();

  /// Segments kept at the end before the start collapses.
  static const _keep = 2;
  static const _collapseAbove = 4;

  @override
  void didUpdateWidget(Breadcrumb old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _toEnd();
  }

  @override
  void initState() {
    super.initState();
    _toEnd();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _hidden(
    BuildContext context,
    List<(String, String)> hidden,
  ) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final at = box.localToGlobal(Offset.zero, ancestor: overlay);
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        at.dx,
        at.dy + box.size.height,
        overlay.size.width - at.dx,
        0,
      ),
      items: [
        for (final (label, path) in hidden)
          PopupMenuItem(
            value: path,
            child: Text(label, style: DelveText.mono),
          ),
      ],
    );
    if (choice != null) widget.onOpen(choice);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final segs = pathSegments(widget.path);
    final collapse = segs.length > _collapseAbove;
    final hidden = collapse ? segs.sublist(0, segs.length - _keep) : null;
    final shown = collapse ? segs.sublist(segs.length - _keep) : segs;
    Widget sep() => SymbolIcon(FileIcons.chevron, size: 16, color: muted);
    final children = <Widget>[
      if (hidden != null) ...[
        Builder(
          builder: (context) => IconButton(
            key: const Key('files.crumb.more'),
            tooltip: hidden.last.$2,
            icon: SymbolIcon(
              FileIcons.ellipsis,
              size: DelveTokens.iconMd,
              color: cs.onSurfaceVariant,
            ),
            onPressed: () => _hidden(context, hidden),
          ),
        ),
        sep(),
      ],
      for (var i = 0; i < shown.length; i++) ...[
        if (i > 0) sep(),
        InkWell(
          key: Key('files.crumb.${shown[i].$2}'),
          onTap: () => widget.onOpen(shown[i].$2),
          borderRadius: BorderRadius.circular(DelveTokens.rxs),
          child: Container(
            height: DelveTokens.touchTarget,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              shown[i].$1,
              style: DelveText.mono.copyWith(
                color: i == shown.length - 1
                    ? cs.onSurface
                    : cs.onSurfaceVariant,
                fontWeight: i == shown.length - 1
                    ? FontWeight.w500
                    : FontWeight.w400,
              ),
            ),
          ),
        ),
      ],
    ];
    return SizedBox(
      height: FilesTokens.breadcrumb,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(left: 10, right: DelveTokens.space2),
        child: Row(children: children),
      ),
    );
  }
}

/// A quick location: its icon, label (a path in mono) and where it goes.
class QuickLocation {
  const QuickLocation(this.icon, this.label, this.path, {this.mono = false});

  final IconData icon;
  final String label;
  final String path;
  final bool mono;
}

/// 48 dp row of 32 dp chips; the current location is an accent-container
/// chip (its own icon, no check mark).
class QuickLocations extends StatelessWidget {
  const QuickLocations({
    super.key,
    required this.locations,
    required this.current,
    required this.onOpen,
  });

  final List<QuickLocation> locations;
  final String? current;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return SizedBox(
      height: FilesTokens.quickRow,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: DelveTokens.space4,
          vertical: (FilesTokens.quickRow - FilesTokens.quickChip) / 2,
        ),
        itemCount: locations.length,
        separatorBuilder: (_, _) => const SizedBox(width: DelveTokens.space2),
        itemBuilder: (context, i) {
          final q = locations[i];
          final on = q.path == current;
          final fg = on ? cs.onPrimaryContainer : cs.onSurfaceVariant;
          return Material(
            color: on ? cs.primaryContainer : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FilesTokens.quickChipRadius),
              side: on
                  ? BorderSide.none
                  : BorderSide(
                      color: cs.outlineVariant,
                      width: DelveTokens.hairline,
                    ),
            ),
            child: InkWell(
              key: Key('files.quick.${q.path}'),
              borderRadius: BorderRadius.circular(FilesTokens.quickChipRadius),
              onTap: () => onOpen(q.path),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    SymbolIcon(q.icon, size: 18, color: fg),
                    const SizedBox(width: 6),
                    Text(
                      q.label,
                      style: q.mono
                          ? DelveText.mono.copyWith(color: fg)
                          : context.text.labelLarge!.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 32 dp: counts (and the filesystem) left, the sort key and direction
/// right (a tap flips it).
class FilesListHeader extends StatelessWidget {
  const FilesListHeader({
    super.key,
    required this.text,
    required this.sortLabel,
    required this.ascending,
    required this.onSort,
  });

  final String text;
  final String sortLabel;
  final bool ascending;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context) {
    final style = context.text.labelMedium!.copyWith(
      color: context.delve.textMuted,
    );
    return SizedBox(
      height: FilesTokens.listHeader,
      child: Padding(
        padding: const EdgeInsets.only(left: DelveTokens.space4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                key: const Key('files.header'),
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            InkWell(
              key: const Key('files.sortKey'),
              onTap: onSort,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DelveTokens.space4,
                ),
                child: Row(
                  children: [
                    Text(sortLabel, style: style),
                    const SizedBox(width: 4),
                    SymbolIcon(
                      ascending ? FileIcons.arrowUp : FileIcons.arrowDown,
                      size: 16,
                      color: context.delve.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The title row's chip while a transfer runs: a progress ring and "1 of 2".
class TransferChip extends StatelessWidget {
  const TransferChip({
    super.key,
    required this.fraction,
    required this.label,
    required this.onTap,
  });

  final double? fraction;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: DelveTokens.space1),
      child: Material(
        color: cs.surfaceContainer,
        shape: const StadiumBorder(),
        child: InkWell(
          key: const Key('files.transferChip'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: FilesTokens.transferChip,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      value: fraction,
                      strokeWidth: 2.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: context.text.labelMedium!.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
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
}

/// A row of the Transfers sheet.
class TransferRow extends StatelessWidget {
  const TransferRow({
    super.key,
    required this.transfer,
    required this.now,
    required this.onCancel,
    required this.onOpen,
    required this.onRetry,
    this.home,
    this.downloads = kDownloadFolder,
  });

  final Transfer transfer;
  final DateTime now;
  final VoidCallback onCancel;

  /// A download's Open; an upload's Show folder.
  final VoidCallback onOpen;
  final VoidCallback onRetry;

  /// The desktop's home (an upload's folder as `~/…`).
  final String? home;

  /// Where the downloads land, as the texts name it (I2: the iOS app's
  /// folder in the Files app).
  final String downloads;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = transfer;
    final d = context.delve;
    final muted = d.textMuted;
    final way = switch (t.kind) {
      TransferKind.download => FileIcons.download,
      TransferKind.upload => FileIcons.upload,
      TransferKind.copy => FileIcons.copy,
      TransferKind.move => FileIcons.move,
    };
    final reading = t.folder && t.files == null;
    final (IconData icon, Color color, String word) = switch (t.state) {
      TransferState.running => (
        way,
        context.delve.signal,
        reading
            ? l.filesTransferReading
            : '${((t.fraction ?? 0) * 100).round()} %',
      ),
      TransferState.queued => (
        FileIcons.queued,
        d.infoFg,
        l.filesTransferQueued,
      ),
      TransferState.done => (FileIcons.done, d.okFg, l.filesTransferDone),
      TransferState.failed => (
        FileIcons.failed,
        d.alertFg,
        l.filesTransferFailed,
      ),
      TransferState.cancelled => (
        FileIcons.cancelled,
        d.infoFg,
        l.filesTransferCancelled,
      ),
    };
    final total = t.total;
    final files = t.files;
    final detail = switch (t.state) {
      TransferState.running when reading => l.filesTransferFound(t.found),
      TransferState.running => [
        if (total == null)
          sizeText(t.bytes)
        else
          l.filesTransferOf(sizeText(t.bytes), sizeText(total)),
        if (files != null) l.filesTransferFiles(t.filesDone, files),
        if (t.speed(now) case final s?) '${sizeText(s.round())}/s',
      ].join(' · '),
      TransferState.queued => total == null ? '' : sizeText(total),
      TransferState.done => [
        ?t.warning,
        if (files != null) l.filesTransferFilesDone(t.filesDone),
        if (t.unreadable > 0) l.filesTransferUnreadable(t.unreadable),
        if (t.leftOut > 0) l.filesTransferLeftOut(t.leftOut),
        if (total != null && t.warning == null) sizeText(total),
        if (t.toDesktop)
          tildePath(parentPath(t.remotePath), home)
        else if (t.phoneFolder case final f?)
          '$downloads/$f'
        else
          l.filesTransferIn(downloads),
      ].join(' · '),
      TransferState.failed => t.error ?? '',
      TransferState.cancelled => '',
    };
    final Widget? action = switch (t.state) {
      TransferState.running || TransferState.queued => IconButton(
        key: Key('files.transfer.cancel.${t.id}'),
        tooltip: l.filesTransferCancel,
        icon: const SymbolIcon(FileIcons.close),
        onPressed: onCancel,
      ),
      // a folder on the phone has nothing to open it in
      TransferState.done when t.folder => null,
      TransferState.done => TextButton(
        key: Key('files.transfer.open.${t.id}'),
        onPressed: onOpen,
        child: Text(t.toDesktop ? l.filesShowFolder : l.filesOpen),
      ),
      TransferState.failed => TextButton(
        key: Key('files.transfer.retry.${t.id}'),
        onPressed: onRetry,
        child: Text(l.filesTransferRetry),
      ),
      TransferState.cancelled => null,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 4, 12),
      child: Row(
        children: [
          FileTile(entry: t.entry),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SymbolIcon(way, size: 16, color: muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: MiddleEllipsis(
                        t.name,
                        style: context.text.bodyMedium!,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    SymbolIcon(
                      t.state == TransferState.done && t.warning != null
                          ? FileIcons.failed
                          : icon,
                      size: 16,
                      filled: true,
                      color: t.state == TransferState.done && t.warning != null
                          ? d.warnFg
                          : color,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      word,
                      style: DelveText.mono.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium!.copyWith(
                          color: muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                if (t.state == TransferState.running) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: reading ? null : t.fraction,
                      minHeight: FilesTokens.transferBar,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ?action,
        ],
      ),
    );
  }
}

/// A centred message: icon, title, body, actions (empty folder, permission
/// denied, not set up, host key changed).
class FilesMessage extends StatelessWidget {
  const FilesMessage({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.actions = const [],
    this.filledIcon = false,
  });

  final IconData icon;
  final String title;
  final Widget? body;
  final List<Widget> actions;
  final bool filledIcon;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DelveTokens.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SymbolIcon(
              icon,
              size: 44,
              filled: filledIcon,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(height: DelveTokens.space4),
            Text(
              title,
              style: context.text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (body != null) ...[
              const SizedBox(height: DelveTokens.space2),
              DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                style: context.text.bodyMedium!.copyWith(
                  color: cs.onSurfaceVariant,
                ),
                child: body!,
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: DelveTokens.space5),
              Wrap(
                spacing: DelveTokens.space2,
                runSpacing: DelveTokens.space2,
                alignment: WrapAlignment.center,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// H5b-2 (DS 36 M6 · B, Ákos 12-08): a folder's list changes on a shared x
/// axis – into a folder the list shown goes [shift] to the left and is gone
/// by 45 %, the new one comes in from [shift] to the right from 40 %; back
/// (Android back, up, the path bar) the other way; on the gentle spring
/// over 260 ms, as a page's container ([DelvePageRoute.curve]). The path
/// bar, the places and the list's header stay put.
///
/// The leaving list keeps its scroll and takes no taps. Each list has its
/// own primary scroll controller (its scrollbar's), so the two can be on
/// screen together. A change while one runs starts again from the list
/// shown; with animations off the list changes at once.
class FolderSwitch extends StatefulWidget {
  const FolderSwitch({
    super.key,
    required this.folder,
    required this.back,
    required this.child,
  });

  /// The folder [child] shows: a change of it switches.
  final String? folder;

  /// The change went back ([FilesService.wentBack]).
  final bool back;
  final Widget child;

  /// How far a list moves (DS: 30 dp).
  static const double shift = 30;

  @override
  State<FolderSwitch> createState() => _FolderSwitchState();
}

class _FolderSwitchState extends State<FolderSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run;

  /// Each list's scroll controller, by its folder.
  final Map<String?, ScrollController> _scrolls = {};

  // the list leaving: its folder and its widget as last built; the way
  // it went
  String? _leaving;
  Widget? _left;
  bool _back = false;

  @override
  void initState() {
    super.initState();
    _run =
        AnimationController(
          vsync: this,
          duration: DelvePageRoute.duration,
          value: 1,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && _left != null) {
            setState(_drop);
          }
        });
  }

  @override
  void didUpdateWidget(FolderSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.folder == oldWidget.folder) return;
    _drop();
    // the first folder, or animations off: at once
    if (oldWidget.folder == null || MediaQuery.disableAnimationsOf(context)) {
      _forget(oldWidget.folder);
      _run.value = 1;
      return;
    }
    _leaving = oldWidget.folder;
    _left = oldWidget.child;
    _back = widget.back;
    _run.forward(from: 0);
  }

  /// The leaving list goes (its controller after the frame: its list
  /// detaches as the frame ends).
  void _drop() {
    final gone = _leaving;
    _leaving = null;
    _left = null;
    if (gone != widget.folder) _forget(gone);
  }

  void _forget(String? folder) {
    if (folder == widget.folder) return;
    final scroll = _scrolls.remove(folder);
    if (scroll == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => scroll.dispose());
  }

  @override
  void dispose() {
    _run.dispose();
    for (final scroll in _scrolls.values) {
      scroll.dispose();
    }
    super.dispose();
  }

  Widget _entry(
    String? folder,
    Widget child, {
    required double shown,
    required double dx,
    required bool leaving,
  }) => KeyedSubtree(
    key: ValueKey<String?>(folder),
    child: IgnorePointer(
      ignoring: leaving,
      child: ExcludeSemantics(
        excluding: leaving,
        child: Opacity(
          opacity: shown,
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: PrimaryScrollController(
              controller: _scrolls[folder] ??= ScrollController(),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, _) {
      final left = _left;
      // DS M6 · B (the prototype's values): the old list gone by 45 %, the
      // new one in from 40 %, both moving 30 dp
      final c = left == null ? 1.0 : DelvePageRoute.curve.transform(_run.value);
      // into a folder: the new list from the right, the old to the left
      final side = _back ? -1.0 : 1.0;
      return Stack(
        fit: StackFit.expand,
        children: [
          if (left != null)
            _entry(
              _leaving,
              left,
              shown: 1 - (c * 2.2).clamp(0.0, 1.0),
              dx: -side * FolderSwitch.shift * c,
              leaving: true,
            ),
          _entry(
            widget.folder,
            widget.child,
            shown: left == null ? 1 : (c * 2.2 - 0.9).clamp(0.0, 1.0),
            dx: left == null ? 0 : side * FolderSwitch.shift * (1 - c),
            leaving: false,
          ),
        ],
      );
    },
  );
}
