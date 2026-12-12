import 'dart:convert';
import 'dart:io';

import 'package:delve/theme/delve_notes.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/news_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The theme must match the design tokens exported from the design system
/// (test/fixtures/design/delve_tokens.json — refresh it from the design
/// artifact when the design changes).
void main() {
  final tokens =
      jsonDecode(
            File('test/fixtures/design/delve_tokens.json').readAsStringSync(),
          )
          as Map<String, Object?>;
  Map<String, Object?> obj(Object? v) => v! as Map<String, Object?>;
  final color = obj(tokens['color']);

  int argb(String v) =>
      v == 'transparent' ? 0x00000000 : int.parse(v.substring(2), radix: 16);

  test('ColorScheme roles match the design', () {
    const cs = delveColorScheme;
    final roles = <String, Object>{
      'brightness': cs.brightness,
      'primary': cs.primary,
      'onPrimary': cs.onPrimary,
      'primaryContainer': cs.primaryContainer,
      'onPrimaryContainer': cs.onPrimaryContainer,
      'secondary': cs.secondary,
      'onSecondary': cs.onSecondary,
      'secondaryContainer': cs.secondaryContainer,
      'onSecondaryContainer': cs.onSecondaryContainer,
      'tertiary': cs.tertiary,
      'onTertiary': cs.onTertiary,
      'tertiaryContainer': cs.tertiaryContainer,
      'onTertiaryContainer': cs.onTertiaryContainer,
      'error': cs.error,
      'onError': cs.onError,
      'errorContainer': cs.errorContainer,
      'onErrorContainer': cs.onErrorContainer,
      'surface': cs.surface,
      'onSurface': cs.onSurface,
      'onSurfaceVariant': cs.onSurfaceVariant,
      'surfaceDim': cs.surfaceDim,
      'surfaceBright': cs.surfaceBright,
      'surfaceContainerLowest': cs.surfaceContainerLowest,
      'surfaceContainerLow': cs.surfaceContainerLow,
      'surfaceContainer': cs.surfaceContainer,
      'surfaceContainerHigh': cs.surfaceContainerHigh,
      'surfaceContainerHighest': cs.surfaceContainerHighest,
      'outline': cs.outline,
      'outlineVariant': cs.outlineVariant,
      'shadow': cs.shadow,
      'scrim': cs.scrim,
      'inverseSurface': cs.inverseSurface,
      'onInverseSurface': cs.onInverseSurface,
      'inversePrimary': cs.inversePrimary,
      'surfaceTint': cs.surfaceTint,
    };
    final design = obj(color['flutterColorScheme']);
    expect(roles.keys.toSet(), design.keys.toSet());
    for (final e in design.entries) {
      if (e.key == 'brightness') {
        expect(cs.brightness, Brightness.dark);
        continue;
      }
      expect(
        (roles[e.key]! as Color).toARGB32(),
        argb(e.value! as String),
        reason: e.key,
      );
    }
  });

  test('DelveColors match the design', () {
    final design = obj(color['flutterDelveColorsExtension']);
    final ours = DelveColors.dark.toMap();
    expect(ours.keys.toList(), design.keys.toList());
    for (final e in design.entries) {
      expect(ours[e.key]!.toARGB32(), argb(e.value! as String), reason: e.key);
    }
  });

  test('text roles match the design', () {
    final typo = obj(tokens['typography']);
    final families = obj(typo['flutterFamilyNames']);
    final tt = delveTextTheme;
    final roles = <String, TextStyle?>{
      'displaySmall': tt.displaySmall,
      'headlineMedium': tt.headlineMedium,
      'headlineSmall': tt.headlineSmall,
      'titleLarge': tt.titleLarge,
      'titleMedium': tt.titleMedium,
      'titleSmall': tt.titleSmall,
      'bodyLarge': tt.bodyLarge,
      'bodyMedium': tt.bodyMedium,
      'bodySmall': tt.bodySmall,
      'labelLarge': tt.labelLarge,
      'labelMedium': tt.labelMedium,
      'labelSmall': tt.labelSmall,
      'mono': DelveText.mono,
      'monoSmall': DelveText.monoSmall,
    };
    final styles = (typo['styles']! as List<Object?>)
        .cast<Map<String, Object?>>();
    expect(styles.map((s) => s['role']).toSet(), roles.keys.toSet());
    for (final s in styles) {
      final role = s['role']! as String;
      final style = roles[role]!;
      final size = (s['sizeSp']! as num).toDouble();
      final line = (s['lineHeight']! as num).toDouble();
      expect(style.fontFamily, families[s['family']], reason: role);
      expect(style.fontSize, size, reason: role);
      expect(style.height! * size, closeTo(line, 0.01), reason: role);
      expect(
        style.fontWeight,
        FontWeight.values[(s['weight']! as int) ~/ 100 - 1],
        reason: role,
      );
      expect(
        style.letterSpacing,
        (s['letterSpacing']! as num).toDouble(),
        reason: role,
      );
      if (style.fontFamily == DelveFonts.display) {
        expect(style.fontFamilyFallback, [DelveFonts.text], reason: role);
      }
    }
  });

  test('spacing, radius, sizes and motion match the design', () {
    final spacing = obj(tokens['spacing']);
    expect(spacing, {
      'space-1': DelveTokens.space1,
      'space-2': DelveTokens.space2,
      'space-3': DelveTokens.space3,
      'space-4': DelveTokens.space4,
      'space-5': DelveTokens.space5,
      'space-6': DelveTokens.space6,
      'space-8': DelveTokens.space8,
    });
    final radius = obj(tokens['radius']);
    expect(radius['radius-xs'], DelveTokens.rxs);
    expect(radius['radius-sm'], DelveTokens.rsm);
    expect(radius['radius-md'], DelveTokens.rmd);
    expect(radius['radius-lg'], DelveTokens.rlg);
    expect(radius['radius-xl'], DelveTokens.rxl);
    expect(obj(tokens['sizes']), {
      'touch-target': DelveTokens.touchTarget,
      'top-bar': DelveTokens.topBar,
      'context-chip': DelveTokens.contextChip,
      'bottom-nav': DelveTokens.bottomNav,
      'list-row': DelveTokens.listRow,
      'composer-min': DelveTokens.composerMin,
      'button': DelveTokens.button,
      'chip': DelveTokens.chip,
      'send-button': DelveTokens.sendButton,
      'nav-dot': DelveTokens.navDot,
      'approvals-badge': DelveTokens.approvalsBadge,
      'terminal-tab-bar': DelveTokens.terminalTabBar,
      'terminal-tab-min-width': DelveTokens.terminalTabMinWidth,
      'terminal-state-line': DelveTokens.terminalStateLine,
      'terminal-state-line-tappable': DelveTokens.terminalStateLineTappable,
      'terminal-extra-keys': DelveTokens.terminalExtraKeys,
      'terminal-hint-strip': DelveTokens.terminalHintStrip,
      'terminal-session-row': DelveTokens.terminalSessionRow,
    });
    final motion = {
      for (final m
          in (tokens['motion']! as List<Object?>).cast<Map<String, Object?>>())
        m['name']: m['ms'],
    };
    expect(motion, {
      'motion-fast': DelveTokens.fast.inMilliseconds,
      'motion-short': DelveTokens.short.inMilliseconds,
      'motion-medium': DelveTokens.medium.inMilliseconds,
      'motion-long': DelveTokens.long.inMilliseconds,
      'motion-caption': DelveTokens.caption.inMilliseconds,
      'motion-progress': DelveTokens.progress.inMilliseconds,
    });
  });

  test(
    'P2 · Ink: ink acts, signal is live and text, the container selects',
    () {
      final theme = buildDelveTheme();
      const cs = delveColorScheme;
      const dc = DelveColors.dark;
      // the three roles: "accent #ECEEF0", "on-accent #1D1E20"
      final roles = obj(obj(tokens['palette'])['roles']);
      List<int> role(String name) => [
        for (final t in (obj(roles[name])['tokens']! as List<Object?>))
          0xFF000000 | int.parse((t! as String).split('#').last, radix: 16),
      ];
      expect(role('action'), [cs.primary.toARGB32(), cs.onPrimary.toARGB32()]);
      expect(role('selection'), [
        cs.primaryContainer.toARGB32(),
        cs.onPrimaryContainer.toARGB32(),
      ]);
      expect(role('live'), [dc.signal.toARGB32(), dc.onSignal.toARGB32()]);
      Color? at(WidgetStateProperty<Color?>? p, [Set<WidgetState>? s]) =>
          p?.resolve(s ?? <WidgetState>{});
      const on = <WidgetState>{WidgetState.selected};
      // ink: the filled action only
      expect(at(theme.filledButtonTheme.style!.backgroundColor), cs.primary);
      expect(theme.floatingActionButtonTheme.backgroundColor, cs.primary);
      // signal: text buttons, switches, checkboxes, radios, progress, focus,
      // the text cursor, the snackbar action
      expect(at(theme.textButtonTheme.style!.foregroundColor), dc.signal);
      expect(at(theme.switchTheme.trackColor, on), dc.signal);
      expect(at(theme.switchTheme.thumbColor, on), dc.onSignal);
      expect(at(theme.checkboxTheme.fillColor, on), dc.signal);
      expect(at(theme.radioTheme.fillColor, on), dc.signal);
      expect(theme.progressIndicatorTheme.color, dc.signal);
      expect(theme.textSelectionTheme.cursorColor, dc.signal);
      expect(
        theme.inputDecorationTheme.focusedBorder!.borderSide.color,
        dc.signal,
      );
      expect(theme.snackBarTheme.actionTextColor, dc.signal);
      expect(theme.snackBarTheme.backgroundColor, cs.surfaceContainerHigh);
      // the selection: segments, chips, toggled icon buttons, the nav item
      final seg = theme.segmentedButtonTheme.style!;
      expect(at(seg.backgroundColor, on), cs.primaryContainer);
      expect(at(seg.foregroundColor, on), cs.onPrimaryContainer);
      expect(theme.chipTheme.selectedColor, cs.primaryContainer);
      final icon = theme.iconButtonTheme.style!;
      expect(at(icon.backgroundColor, on), cs.primaryContainer);
      expect(at(icon.foregroundColor, on), cs.onPrimaryContainer);
      expect(at(icon.backgroundColor), isNull);
    },
  );

  test('News topic colours match the design', () {
    final news = obj(tokens['news']);
    int hex(Object? v) =>
        0xFF000000 | int.parse((v! as String).substring(1), radix: 16);
    void check(TopicStyle s, Map<String, Object?> t, String id) {
      expect(s.color.toARGB32(), hex(t['color']), reason: id);
      expect(s.tag.toARGB32(), hex(t['tagTint']), reason: id);
      expect(s.tile.toARGB32(), hex(t['tileTint']), reason: id);
      expect(s.readLabel.toARGB32(), hex(t['readLabel']), reason: id);
      expect(s.readEdge.toARGB32(), hex(t['readEdge']), reason: id);
    }

    final topics = obj(news['topics']);
    expect(topics, hasLength(9));
    for (final e in topics.entries) {
      check(TopicStyle.of(e.key), obj(e.value), e.key);
    }
    check(TopicStyle.fallback, obj(news['topicFallback']), 'fallback');
  });

  test('Notes (38) match the design', () {
    final notes = obj(tokens['notes']);
    final page = obj(notes['page']);
    final search = obj(page['search']);
    expect(search['height'], DelveNotes.searchHeight);
    expect(search['radius'], DelveNotes.searchRadius);
    expect(search['marginH'], DelveNotes.searchMargin);
    expect(search['top'], DelveNotes.searchTop);
    final chips = obj(page['chips']);
    expect(chips['top'], DelveNotes.chipsTop);
    expect(chips['height'], DelveNotes.chipHeight);
    expect(chips['gap'], DelveNotes.chipGap);
    expect(chips['checklistGlyph'], DelveNotes.chipGlyph);
    final section = obj(page['sectionLabel']);
    expect(section['left'], DelveNotes.sectionLeft);
    expect(section['bottom'], DelveNotes.sectionBottom);
    final grid = obj(page['grid']);
    expect(grid['columns'], DelveNotes.gridColumns);
    expect(grid['marginH'], DelveNotes.gridMargin);
    expect(grid['gap'], DelveNotes.gridGap);
    expect(grid['staggered'], isTrue);
    final fab = obj(page['fab']);
    expect(fab['size'], DelveNotes.fab);
    expect(fab['right'], DelveNotes.fabRight);
    expect(fab['bottom'], DelveNotes.fabBottom);
    expect(page['doneRow'], DelveNotes.doneRow);
    expect(obj(page['quickAdd'])['height'], DelveNotes.quickAddHeight);

    final card = obj(notes['card']);
    expect(card['radius'], DelveNotes.cardRadius);
    expect(card['padding'], [
      DelveNotes.cardPadding.left,
      DelveNotes.cardPadding.top,
    ]);
    void style(Map<String, Object?> t, TextStyle s, String id) {
      if (t['weight'] case final int w) {
        expect(s.fontWeight, FontWeight.values[w ~/ 100 - 1], reason: id);
      }
      expect(s.fontSize, t['size'], reason: id);
      expect(s.fontSize! * s.height!, closeTo(t['line']! as num, 0.01));
    }

    final title = obj(card['title']);
    style(title, DelveNotes.cardTitle, 'card title');
    expect(title['bottom'], DelveNotes.cardTitleBottom);
    final preview = obj(card['preview']);
    style(preview, DelveNotes.cardPreview, 'card preview');
    expect(preview['maxLines'], DelveNotes.previewMaxLines);
    final checklist = obj(card['checklist']);
    expect(checklist['box'], DelveNotes.cardBox);
    expect(checklist['boxRadius'], DelveNotes.cardBoxRadius);
    expect(checklist['boxStroke'], DelveNotes.cardBoxStroke);
    expect(checklist['gap'], DelveNotes.cardItemGap);
    expect(checklist['top'], DelveNotes.cardItemsTop);
    final pin = obj(card['pin']);
    expect(pin['size'], DelveNotes.pinIcon);
    expect(pin['inset'], DelveNotes.pinInset);
    final agent = obj(card['agentMark']);
    expect(agent['iconSize'], DelveNotes.agentIcon);
    expect(agent['top'], DelveNotes.agentTop);
    final task = obj(card['task']);
    expect(task['check'], DelveNotes.taskCheck);
    expect(task['checkStroke'], DelveNotes.taskCheckStroke);
    expect(task['gap'], DelveNotes.taskGap);
    expect(task['padding'], DelveNotes.taskPadding.top);
    // the quick-add row's top: the DS's 6 is 12 here – as far from the
    // chips as the first card (#110)
    expect(obj(page['quickAdd'])['top'], 6);
    expect(DelveNotes.quickAddTop, DelveTokens.space3);
    final folders = obj(notes['folders']);
    expect(folders['managerRow'], DelveNotes.managerRow);
    expect(folders['moveRow'], DelveNotes.moveRow);
    expect(folders['typeCardRadius'], DelveNotes.typeCardRadius);
    expect(obj(card['hit'])['radius'], DelveNotes.hitRadius);
    expect(obj(card['selected'])['checkBox'], DelveNotes.selectBox);
    expect(obj(card['lifted'])['scale'], DelveNotes.liftedScale);

    final editor = obj(notes['editor']);
    expect(editor['bar'], DelveNotes.editorBar);
    expect(editor['marginH'], DelveNotes.editorMargin);
    expect(obj(editor['folderPill'])['height'], DelveNotes.folderPillHeight);
    style(obj(editor['title']), DelveNotes.editorTitle, 'editor title');
    final body = obj(editor['body']);
    style(body, DelveNotes.editorBody, 'editor body');
    expect(body['paragraphGap'], DelveNotes.paragraphGap);
    final item = obj(editor['item']);
    expect(item['box'], DelveNotes.itemBox);
    expect(item['gap'], DelveNotes.itemGap);
    expect(obj(editor['checkedRow'])['height'], DelveNotes.checkedRow);
    expect(obj(editor['toolbar'])['height'], DelveNotes.toolbarHeight);
    expect(obj(editor['foot'])['bottom'], DelveNotes.footBottom);
    expect(notes['trashDays'], DelveNotes.trash.inDays);

    final assistant = obj(notes['assistant']);
    expect(assistant['maxPills'], DelveNotes.assistantMaxPills);
    expect(assistant['discGive'], DelveNotes.assistantDiscGive);
    final pill = obj(assistant['pill']);
    expect(pill['height'], DelveNotes.assistantPillHeight);
    expect(pill['gap'], DelveNotes.assistantPillGap);
    expect(pill['right'], DelveNotes.assistantPillRight);
    expect(pill['hotScale'], DelveNotes.assistantHotScale);
    expect(assistant['staggerMs'], DelveNotes.assistantStagger.inMilliseconds);
    expect(
      assistant['retractStaggerMs'],
      DelveNotes.assistantRetractStagger.inMilliseconds,
    );
    expect(
      assistant['textFlightMs'],
      DelveNotes.assistantTextFlight.inMilliseconds,
    );
    expect(
      obj(assistant['savedCard'])['seconds'],
      DelveNotes.assistantSavedCard.inSeconds,
    );
    final tick = obj(obj(notes['motion'])['tick']);
    expect(tick['strikeMs'], DelveNotes.strike.inMilliseconds);
    expect(tick['restMs'], DelveNotes.checkedRest.inMilliseconds);
    expect(tick['leaveMs'], DelveNotes.taskLeave.inMilliseconds);

    // More: the Notes tile, 10 under the power strip
    final tile = obj(obj(tokens['more'])['notesTile']);
    expect(tile['gap'], DelveNotes.tileGap);
  });

  test('no glow: shadows are neutral black, surface tint is off', () {
    for (final s in [...DelveTokens.elevation1, ...DelveTokens.elevation2]) {
      expect(s.color.toARGB32() & 0x00FFFFFF, 0, reason: 'coloured shadow');
      expect(s.spreadRadius, 0);
    }
    expect(DelveTokens.elevation1.length, 1);
    expect(DelveTokens.elevation2.length, 1);
    final theme = buildDelveTheme();
    expect(theme.colorScheme.surfaceTint.toARGB32(), 0);
    expect(theme.appBarTheme.surfaceTintColor?.toARGB32(), 0);
    expect(theme.extension<DelveColors>(), isNotNull);
    expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
  });
}
