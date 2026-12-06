import '../l10n/strings.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'theme.dart';

class CodeBlockBuilder extends MarkdownElementBuilder {
  CodeBlockBuilder({required this.selectable});
  final bool selectable;

  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.whereType<md.Element>().firstOrNull;
    final language = code?.attributes['class']
        ?.replaceFirst('language-', '')
        .split(' ')
        .first;
    return MarkdownCodeBlock(
      code: element.textContent,
      language: language,
      selectable: selectable,
    );
  }
}

class MarkdownCodeBlock extends StatefulWidget {
  const MarkdownCodeBlock({
    super.key,
    required this.code,
    this.language,
    this.selectable = true,
  });
  final String code;
  final String? language;
  final bool selectable;

  @override
  State<MarkdownCodeBlock> createState() => _MarkdownCodeBlockState();
}

class _MarkdownCodeBlockState extends State<MarkdownCodeBlock> {
  final scroll = ScrollController();
  Timer? feedback;
  bool hovered = false, focused = false, copied = false;

  @override
  void dispose() {
    feedback?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> copy() async {
    await guard(context, () async {
      await Clipboard.setData(ClipboardData(text: widget.code));
      if (!mounted) return;
      setState(() => copied = true);
      feedback?.cancel();
      feedback = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => copied = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final touch =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    final showCopy = touch || hovered || focused || copied;
    final actionSize = touch ? 44.0 : 32.0;
    final language = widget.language;
    // The Markdown parser terminates the last code line with a newline.
    // Keep that newline when copying, without painting an extra empty row.
    final text = widget.code.endsWith('\n')
        ? widget.code.substring(0, widget.code.length - 1)
        : widget.code;
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: 13,
      height: 1.55,
      color: context.palette.text,
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.palette.raised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: actionSize),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (language != null && language.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 16),
                        child: Text(
                          language,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.palette.muted,
                          ),
                        ),
                      ),
                    Scrollbar(
                      controller: scroll,
                      child: SingleChildScrollView(
                        controller: scroll,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(left: 16, right: 4),
                        child: widget.selectable
                            ? SelectableText(text, style: style)
                            : Text(text, style: style),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          MouseRegion(
            onEnter: (_) => setState(() => hovered = true),
            onExit: (_) => setState(() => hovered = false),
            child: SizedBox.square(
              dimension: actionSize,
              child: Focus(
                onFocusChange: (value) => setState(() => focused = value),
                child: IgnorePointer(
                  ignoring: !showCopy,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: showCopy ? 1 : 0,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: copied
                          ? tr("Скопировано")
                          : tr("Скопировать код"),
                      onPressed: copy,
                      icon: Icon(
                        copied ? Icons.check_rounded : Icons.copy_rounded,
                        size: 18,
                        color: copied
                            ? context.accentColor
                            : context.palette.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
