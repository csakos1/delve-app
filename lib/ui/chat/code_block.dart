import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/page_scaffolds.dart';

/// A fenced code block of an answer (`pre`) as [CodeBlock]: its language
/// (` ```bash `) and the code.
class CodeBlockBuilder extends MarkdownElementBuilder {
  CodeBlockBuilder({required this.codeStyle, required this.padding});

  final TextStyle codeStyle;
  final EdgeInsets padding;

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    String? language;
    final children = element.children ?? const <md.Node>[];
    final first = children.isEmpty ? null : children.first;
    if (first is md.Element) {
      final cls = first.attributes['class'] ?? '';
      if (cls.startsWith('language-')) language = cls.substring(9);
    }
    final code = element.textContent.replaceFirst(RegExp(r'\n$'), '');
    return CodeBlock(
      code: code,
      language: language,
      style: codeStyle,
      padding: padding,
    );
  }
}

/// A code block as in Claude: a head with the language on the left and a
/// copy button on the right, the code under it, scrolled sideways when a
/// line is long. In the desktop chat's selection area the code is its own
/// selection region (a drag in it selects it, Ctrl+C copies); elsewhere a
/// selectable text. The head is never part of a selection.
class CodeBlock extends StatefulWidget {
  const CodeBlock({
    super.key,
    required this.code,
    this.language,
    required this.style,
    this.padding = const EdgeInsets.all(DelveTokens.space3),
  });

  final String code;
  final String? language;
  final TextStyle style;
  final EdgeInsets padding;

  /// How long the button shows the tick after a copy.
  static const Duration copiedFor = Duration(seconds: 2);

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  final ScrollController _scroll = ScrollController();
  Timer? _copied;

  @override
  void dispose() {
    _copied?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    context.haptic(HapticRecipe.copy);
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    _copied?.cancel();
    setState(() => _copied = Timer(CodeBlock.copiedFor, _reset));
  }

  void _reset() {
    if (mounted) setState(() => _copied = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final muted = context.delve.textMuted;
    final copied = _copied != null;
    final inArea = SelectionContainer.maybeOf(context) != null;
    final text = Text(
      widget.code,
      key: const Key('codeBlock.code'),
      style: widget.style,
      softWrap: false,
    );
    final head = SelectionContainer.disabled(
      child: Container(
        key: const Key('codeBlock.head'),
        height: 34,
        padding: const EdgeInsets.only(
          left: DelveTokens.space3,
          right: DelveTokens.space1,
        ),
        decoration: BoxDecoration(
          color: context.colors.surfaceContainer,
          border: Border(
            bottom: BorderSide(
              color: context.colors.outlineVariant,
              width: DelveTokens.hairline,
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.language ?? l.chatCodeLabel,
                key: const Key('codeBlock.language'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DelveText.monoSmall.copyWith(color: muted),
              ),
            ),
            IconButton(
              key: const Key('codeBlock.copy'),
              tooltip: copied ? l.copied : l.chatCodeCopy,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              padding: EdgeInsets.zero,
              onPressed: () => unawaited(_copy()),
              icon: CopyRoll(
                copied: copied,
                child: SymbolIcon(
                  copied ? DelveIcons.check : DelveIcons.copy,
                  size: DelveTokens.iconSm,
                  color: copied ? context.delve.signal : muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // H5-0: the lab's probe (what a code block costs)
    return CostProbe(
      label: 'code',
      child: Column(
        key: const Key('codeBlock'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: widget.padding,
              // its own region: the chat's area does not reach into a
              // sideways scroll, so the code was not selectable there
              child: inArea
                  ? SelectionArea(contextMenuBuilder: null, child: text)
                  : SelectableText(
                      widget.code,
                      key: const Key('codeBlock.code'),
                      style: widget.style,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Copy → check (round 16, S2): the copy icon rolls up and out, the check
/// rolls in from below on the bouncy curve, like the assistant's disc; and
/// back the other way. With reduced motion it swaps at once.
class CopyRoll extends StatelessWidget {
  const CopyRoll({super.key, required this.copied, required this.child});

  final bool copied;

  /// The icon for [copied] (the check, or the copy icon).
  final Widget child;

  static const Duration duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : duration,
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (icon, animation) {
      // the new icon comes from below; the old one leaves upward
      final incoming = icon.key == ValueKey<bool>(copied);
      return ClipRect(
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(0, incoming ? 0.8 : -0.8),
            end: Offset.zero,
          ).animate(animation),
          child: FadeTransition(opacity: animation, child: icon),
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey<bool>(copied), child: child),
  );
}
