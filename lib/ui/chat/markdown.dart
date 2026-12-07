import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import 'code_block.dart';

/// Assistant text as Markdown in the chat's type roles: body in bodyLarge,
/// inline code in mono at 0.88 em on surface-2, code blocks in a surface-1
/// well with a head – the language and a copy button ([CodeBlock]). Links
/// are copied (the app opens no browser).
class DelveMarkdown extends StatelessWidget {
  const DelveMarkdown({super.key, required this.data});

  final String data;

  static MarkdownStyleSheet styleSheet(BuildContext context) {
    final cs = context.colors;
    final text = context.text;
    final body = text.bodyLarge!;
    final codeSize = (body.fontSize ?? 15) * 0.88;
    return MarkdownStyleSheet.fromTheme(context.theme).copyWith(
      p: body,
      a: body.copyWith(
        color: context.delve.signal,
        decoration: TextDecoration.underline,
        decorationColor: context.delve.signal,
      ),
      listBullet: body,
      h1: text.titleLarge,
      h2: text.titleMedium,
      h3: text.titleSmall,
      h4: text.titleSmall,
      h5: text.titleSmall,
      h6: text.titleSmall,
      strong: const TextStyle(fontWeight: FontWeight.w600),
      em: const TextStyle(fontStyle: FontStyle.italic),
      blockquote: body.copyWith(color: cs.onSurfaceVariant),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: cs.outlineVariant, width: 2)),
      ),
      blockquotePadding: const EdgeInsets.only(left: DelveTokens.space3),
      code: DelveText.mono.copyWith(
        fontSize: codeSize,
        color: cs.onSurface,
        backgroundColor: cs.surfaceContainer,
      ),
      codeblockPadding: const EdgeInsets.fromLTRB(
        DelveTokens.space3,
        DelveTokens.space3,
        DelveTokens.space3,
        DelveTokens.space3,
      ),
      codeblockDecoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(
          color: cs.outlineVariant,
          width: DelveTokens.hairline,
        ),
        borderRadius: BorderRadius.circular(DelveTokens.rmd),
      ),
      tableBody: body,
      tableHead: text.titleSmall,
      tableBorder: TableBorder.all(
        color: cs.outlineVariant,
        width: DelveTokens.hairline,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: cs.outlineVariant,
            width: DelveTokens.hairline,
          ),
        ),
      ),
      blockSpacing: DelveTokens.space3,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sheet = styleSheet(context);
    // H5-0: the lab's probe (what a message's Markdown costs)
    return CostProbe(
      label: 'markdown',
      child: MarkdownBody(
        data: data,
        builders: {
          'pre': CodeBlockBuilder(
            codeStyle: sheet.code!.copyWith(
              backgroundColor: Colors.transparent,
            ),
            padding: sheet.codeblockPadding!,
          ),
        },
        // in the desktop's selection area the area selects (one selection
        // across messages); elsewhere each block its own
        selectable: SelectionContainer.maybeOf(context) == null,
        styleSheet: sheet,
        onTapLink: (text, href, title) {
          if (href == null) return;
          context.haptic(HapticRecipe.copy);
          unawaited(Clipboard.setData(ClipboardData(text: href)));
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).chatLinkCopied),
              ),
            );
        },
      ),
    );
  }
}
