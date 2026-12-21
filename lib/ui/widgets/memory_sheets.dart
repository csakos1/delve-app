import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/project_page.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../general/general_widgets.dart' show DelveFilterChip;
import 'memory_ui.dart';
import 'page_scaffolds.dart';

export 'memory_ui.dart' show memoryTextOf;

/// What a memory sheet did.
enum MemoryEvent { added, saved, accepted, closed, deleted }

typedef MemoryChange = ({MemoryEvent event, ProjectMemory entry});

/// A new entry (the ink button; a message's menu): the text, its kind and
/// Cloud – Cancel · Add. The user's own is accepted at once.
Future<MemoryChange?> showAddMemory(
  BuildContext context, {
  required String projectId,
  String text = '',
  String? conversationId,
}) => _show(
  context,
  _MemorySheet(
    projectId: projectId,
    text: text,
    conversationId: conversationId,
  ),
);

/// An entry (a tap on its row), or a suggestion before it is accepted (its
/// edit control: the ink button then is Accept).
Future<MemoryChange?> showMemoryEntry(
  BuildContext context, {
  required ProjectMemory entry,
  required String source,
}) => _show(
  context,
  _MemorySheet(
    projectId: entry.projectId,
    entry: entry,
    source: source,
    text: entry.text,
    conversationId: entry.conversationId,
  ),
);

/// A plain sheet: one types in it (Ákos 12-06). It stays until the server
/// has the change, so a failure loses nothing.
Future<MemoryChange?> _show(BuildContext context, _MemorySheet sheet) =>
    showModalBottomSheet<MemoryChange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => sheet,
    );

class _MemorySheet extends ConsumerStatefulWidget {
  const _MemorySheet({
    required this.projectId,
    required this.text,
    required this.conversationId,
    this.entry,
    this.source,
  });

  final String projectId;

  /// Null: a new one.
  final ProjectMemory? entry;

  /// Who wrote it ([memorySource]).
  final String? source;
  final String text;
  final String? conversationId;

  @override
  ConsumerState<_MemorySheet> createState() => _MemorySheetState();
}

class _MemorySheetState extends ConsumerState<_MemorySheet> {
  late final _text = TextEditingController(text: widget.text);
  final _note = TextEditingController();
  late MemoryKind _kind = widget.entry?.kind ?? MemoryKind.fact;
  late bool _cloud = widget.entry?.cloud ?? false;

  /// Close… was tapped: the foot asks for the closing note.
  bool _closing = false;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _text.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _proposed => widget.entry?.state == MemoryState.proposed;

  String get _clean => _text.text.trim();

  /// What differs from the entry; [state] moves it too.
  ProjectMemoryPatch _changes(
    ProjectMemory entry, {
    MemoryState? state,
    String? note,
  }) => ProjectMemoryPatch(
    text: _clean == entry.text ? null : _clean,
    kind: _kind == entry.kind ? null : _kind,
    cloud: _cloud == entry.cloud ? null : _cloud,
    state: state,
    closedNote: note,
  );

  /// Asks the server; the sheet closes when it has answered.
  Future<void> _run(
    Future<MemoryChange?> Function(ProjectPageController page) ask,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final change = await ask(
        ref.read(projectPageProvider(widget.projectId).notifier),
      );
      if (mounted) Navigator.of(context).pop(change);
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e;
      });
    }
  }

  static MemoryChange? _done(MemoryEvent event, ProjectMemory? entry) =>
      entry == null ? null : (event: event, entry: entry);

  void _save() {
    if (_clean.isEmpty) return;
    final entry = widget.entry;
    if (entry == null) {
      unawaited(
        _run(
          (page) async => _done(
            MemoryEvent.added,
            await page.addMemory(
              ProjectMemoryIn(
                kind: _kind,
                text: _clean,
                cloud: _cloud,
                conversationId: widget.conversationId,
              ),
            ),
          ),
        ),
      );
      return;
    }
    if (_proposed) {
      unawaited(
        _run(
          (page) async => _done(
            MemoryEvent.accepted,
            await page.patchMemory(
              entry.id,
              _changes(entry, state: MemoryState.accepted),
            ),
          ),
        ),
      );
      return;
    }
    final changes = _changes(entry);
    if (changes.body().isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    unawaited(
      _run(
        (page) async =>
            _done(MemoryEvent.saved, await page.patchMemory(entry.id, changes)),
      ),
    );
  }

  void _close(ProjectMemory entry) {
    if (_clean.isEmpty) return;
    final note = _note.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    unawaited(
      _run(
        (page) async => _done(
          MemoryEvent.closed,
          await page.patchMemory(
            entry.id,
            _changes(
              entry,
              state: MemoryState.closed,
              note: note.isEmpty ? null : note,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(ProjectMemory entry) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.memoryDeleteTitle(entry.no)),
        content: Text(l.memoryDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            key: const Key('memory.delete.confirm'),
            style: TextButton.styleFrom(foregroundColor: context.delve.alertFg),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.projectDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run((page) async {
      await page.deleteMemory(entry.id);
      return (event: MemoryEvent.deleted, entry: entry);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    // watched: it is kept while the sheet asks (opened from a chat, its page
    // is not there)
    final view = ref.watch(projectPageProvider(widget.projectId));
    final localOnly = view.detail?.project.localOnly ?? false;
    final entry = widget.entry;
    final error = _error;
    final ready = !_busy && _clean.isNotEmpty;
    // the text of a proposal to close an entry is the closing note
    final closes = entry?.closesId != null;
    final muted = context.text.labelMedium!.copyWith(color: d.textMuted);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        DelveTokens.space6,
        DelveTokens.space2,
        DelveTokens.space6,
        DelveTokens.space6 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        key: const Key('memory.sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (entry != null) ...[
                Text(
                  '#${entry.no}',
                  style: DelveText.mono.copyWith(color: d.textMuted),
                ),
                const SizedBox(width: DelveTokens.space2),
              ],
              Expanded(
                child: Text(
                  entry == null
                      ? l.memoryNew
                      : _proposed
                      ? l.memorySuggestion
                      : l.memoryEntry,
                  style: context.text.titleLarge!.copyWith(
                    fontSize: 22,
                    height: 28 / 22,
                  ),
                ),
              ),
              if (entry != null && !_proposed)
                IconButton(
                  key: const Key('memory.delete'),
                  tooltip: l.projectDelete,
                  onPressed: _busy ? null : () => unawaited(_delete(entry)),
                  icon: SymbolIcon(DelveIcons.delete, color: d.alertFg),
                ),
            ],
          ),
          const SizedBox(height: DelveTokens.space3),
          TextField(
            key: const Key('memory.field'),
            controller: _text,
            autofocus: entry == null && widget.text.isEmpty,
            minLines: 2,
            maxLines: 6,
            maxLength: kMemoryTextMax,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l.memoryText,
              alignLabelWithHint: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (!closes) ...[
            const SizedBox(height: DelveTokens.space2),
            Text(l.memoryKind, style: muted),
            const SizedBox(height: DelveTokens.space2),
            Wrap(
              spacing: DelveTokens.space2,
              runSpacing: DelveTokens.space2,
              children: [
                for (final k in kMemoryOrder.reversed)
                  DelveFilterChip(
                    key: Key('memory.kind.${k.name}'),
                    selected: _kind == k,
                    icon: memoryIcon(k),
                    label: memoryWord(l, k),
                    semantics: memoryWord(l, k),
                    onTap: () => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: DelveTokens.space2),
            SwitchListTile(
              key: const Key('memory.cloudSwitch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l.memoryCloud),
              subtitle: Text(
                localOnly ? l.memoryCloudLocalOnly : l.memoryCloudSub,
              ),
              value: _cloud,
              onChanged: localOnly
                  ? null
                  : context.toggling((on) => setState(() => _cloud = on)),
            ),
          ],
          if (widget.source case final source?) ...[
            const SizedBox(height: DelveTokens.space1),
            Text(source, style: muted),
          ],
          if (_closing) ...[
            const SizedBox(height: DelveTokens.space4),
            TextField(
              key: const Key('memory.note'),
              controller: _note,
              autofocus: true,
              maxLength: kMemoryNoteMax,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l.memoryClosingNote,
                counterText: '',
              ),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: DelveTokens.space2),
            Text(
              l.memorySaveFailed(apiErrorText(l, error)),
              key: const Key('memory.error'),
              style: context.text.bodySmall!.copyWith(color: d.alertFg),
            ),
          ],
          const SizedBox(height: DelveTokens.space4),
          Row(
            children: [
              if (!_closing &&
                  entry != null &&
                  entry.state == MemoryState.accepted &&
                  memoryCloses(entry.kind))
                OutlinedButton(
                  key: const Key('memory.close'),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _closing = true),
                  child: Text(l.memoryCloseMore),
                ),
              const Spacer(),
              TextButton(
                key: const Key('memory.cancel'),
                onPressed: _closing
                    ? () => setState(() => _closing = false)
                    : () => Navigator.of(context).pop(),
                child: Text(l.cancel),
              ),
              const SizedBox(width: DelveTokens.space2),
              if (_closing && entry != null)
                FilledButton(
                  key: const Key('memory.closeEntry'),
                  onPressed: ready ? () => _close(entry) : null,
                  child: Text(l.memoryCloseEntry),
                )
              else
                FilledButton(
                  key: const Key('memory.save'),
                  onPressed: ready ? _save : null,
                  child: Text(
                    entry == null
                        ? l.memoryAdd
                        : _proposed
                        ? l.memoryAccept
                        : l.projectSave,
                  ),
                ),
            ],
          ),
          if (entry == null) ...[
            const SizedBox(height: DelveTokens.space2),
            Text(
              l.memoryAddHint,
              textAlign: TextAlign.end,
              style: context.text.bodySmall!.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
