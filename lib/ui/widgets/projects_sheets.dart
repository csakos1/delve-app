import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../api/models/models.dart';
import '../../app/projects.dart';
import '../../general/general_providers.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../general/general_widgets.dart' show DelveFilterChip;

/// The server's limits (`projects/core.py`).
const int kProjectNameMax = 80;
const int kProjectDescriptionMax = 500;

/// New project (40-25): the name, one line about it, a template and Local
/// only – Cancel · Create. A plain sheet: one types in it (Ákos 12-06). It
/// stays until the server has the project, so a failure loses nothing; the
/// made project, or null.
Future<Project?> showNewProject(BuildContext context) =>
    showModalBottomSheet<Project>(
      context: context,
      // over the floating bar (opened from the Chats tab)
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _NewProjectSheet(),
    );

class _NewProjectSheet extends ConsumerStatefulWidget {
  const _NewProjectSheet();

  @override
  ConsumerState<_NewProjectSheet> createState() => _NewProjectSheetState();
}

class _NewProjectSheetState extends ConsumerState<_NewProjectSheet> {
  /// Made here, so that a second try after a lost answer gives the same
  /// project.
  final String _id = const Uuid().v7();
  final _name = TextEditingController();
  final _description = TextEditingController();
  ProjectTemplate _template = ProjectTemplate.none;
  bool _localOnly = false;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy || projectLineOf(_name.text).isEmpty) return;
    final project = newProjectIn(
      id: _id,
      name: _name.text,
      description: _description.text,
      template: _template,
      localOnly: _localOnly,
      generalKey: ref.read(generalKeyProvider).value != null,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final made = await ref.read(projectsProvider.notifier).create(project);
      if (mounted) Navigator.of(context).pop(made);
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e;
      });
    }
  }

  static String _label(AppLocalizations l, ProjectTemplate t) => switch (t) {
    ProjectTemplate.none => l.projectTemplateNone,
    ProjectTemplate.coding => l.projectTemplateCoding,
    ProjectTemplate.research => l.projectTemplateResearch,
    ProjectTemplate.machine => l.projectTemplateMachine,
  };

  /// What the chosen template fills in.
  String _presets(AppLocalizations l, {required bool general}) {
    if (_template == ProjectTemplate.none) return l.projectTemplateNoneBody;
    return switch (_template.kind(general: general)) {
      ProjectChatKind.general => l.projectTemplateGeneralBody,
      _ => l.projectTemplateAgentBody,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final general = ref.watch(generalKeyProvider).value != null && !_localOnly;
    final error = _error;
    final ready = !_busy && projectLineOf(_name.text).isNotEmpty;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        DelveTokens.space6,
        DelveTokens.space2,
        DelveTokens.space6,
        DelveTokens.space6 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        key: const Key('projects.new'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.projectNew,
            style: context.text.titleLarge!.copyWith(
              fontSize: 22,
              height: 28 / 22,
            ),
          ),
          const SizedBox(height: DelveTokens.space4),
          TextField(
            key: const Key('projects.new.name'),
            controller: _name,
            autofocus: true,
            maxLength: kProjectNameMax,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: l.projectName,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: DelveTokens.space3),
          TextField(
            key: const Key('projects.new.description'),
            controller: _description,
            maxLength: kProjectDescriptionMax,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: l.projectDescription,
              hintText: l.projectDescriptionHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: DelveTokens.space4),
          Text(
            l.projectTemplate,
            style: context.text.labelMedium!.copyWith(color: d.textMuted),
          ),
          const SizedBox(height: DelveTokens.space2),
          Wrap(
            spacing: DelveTokens.space2,
            runSpacing: DelveTokens.space2,
            children: [
              for (final t in ProjectTemplate.values)
                DelveFilterChip(
                  key: Key('projects.new.template.${t.name}'),
                  selected: _template == t,
                  icon: null,
                  label: _label(l, t),
                  semantics: l.projectTemplateLabel(_label(l, t)),
                  onTap: () => setState(() => _template = t),
                ),
            ],
          ),
          const SizedBox(height: DelveTokens.space2),
          Text(
            _presets(l, general: general),
            key: const Key('projects.new.presets'),
            style: context.text.bodySmall!.copyWith(color: cs.onSurfaceVariant),
          ),
          if (_template.instructions.isNotEmpty) ...[
            const SizedBox(height: DelveTokens.space1),
            // it goes with every chat of the project: shown before it is
            // made
            Text(
              _template.instructions,
              key: const Key('projects.new.instructions'),
              style: context.text.bodySmall!.copyWith(color: d.textMuted),
            ),
          ],
          const SizedBox(height: DelveTokens.space2),
          SwitchListTile(
            key: const Key('projects.new.localOnly'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.projectLocalOnly),
            subtitle: Text(l.projectLocalOnlySub),
            value: _localOnly,
            onChanged: context.toggling(
              (on) => setState(() => _localOnly = on),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: DelveTokens.space2),
            Text(
              l.projectCreateFailed(apiErrorText(l, error)),
              key: const Key('projects.new.error'),
              style: context.text.bodySmall!.copyWith(color: d.alertFg),
            ),
          ],
          const SizedBox(height: DelveTokens.space4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const Key('projects.new.cancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.cancel),
              ),
              const SizedBox(width: DelveTokens.space2),
              FilledButton(
                key: const Key('projects.new.create'),
                onPressed: ready ? () => unawaited(_create()) : null,
                child: Text(l.projectCreate),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
