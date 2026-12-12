import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../screens/glossary_screen.dart';
import '../services/glossary_service.dart';

/// Menampilkan teks dengan garis bawah putus-putus pada istilah pertanian
/// yang ada di Glosarium. Menekan istilah akan memunculkan bottom sheet arti singkat
/// dan tombol "Lihat di Glosarium".
class GlossaryText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;

  const GlossaryText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });

  static Future<void> showTermSheet(
    BuildContext context,
    GlossaryEntry entry,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book, color: Colors.green.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.term,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                entry.category,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.green.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                entry.definition,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
              if (entry.example.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Contoh: ${entry.example}',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => GlossaryScreen(initialQuery: entry.term),
                      ),
                    );
                  },
                  icon: const Icon(Icons.search),
                  label: const Text('Lihat di Glosarium'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  State<GlossaryText> createState() => _GlossaryTextState();
}

class _GlossaryTextState extends State<GlossaryText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    if (GlossaryService.entries.isEmpty) {
      GlossaryService.ensureLoaded().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final baseStyle = widget.style ?? DefaultTextStyle.of(context).style;
    if (GlossaryService.entries.isEmpty) {
      return Text(
        widget.text,
        style: baseStyle,
        textAlign: widget.textAlign,
        maxLines: widget.maxLines,
      );
    }

    // Urutkan kata kunci dari terpanjang agar "laba bersih" cocok sebelum kata pendek
    final sortedTerms = List<String>.of(GlossaryService.autoHighlightTerms)
      ..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp(
      '\\b(${sortedTerms.map(RegExp.escape).join('|')})\\b',
      caseSensitive: false,
    );

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(widget.text)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(
            text: widget.text.substring(cursor, match.start),
            style: baseStyle,
          ),
        );
      }
      final matchedWord = widget.text.substring(match.start, match.end);
      final entry = GlossaryService.findByKeyword(matchedWord);
      if (entry != null) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => GlossaryText.showTermSheet(context, entry);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: matchedWord,
            recognizer: recognizer,
            style: baseStyle.copyWith(
              color: Colors.green.shade900,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: Colors.green.shade700,
              decorationThickness: 2,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: matchedWord, style: baseStyle));
      }
      cursor = match.end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor), style: baseStyle));
    }

    return Text.rich(
      TextSpan(children: spans),
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
      overflow: widget.maxLines != null
          ? TextOverflow.ellipsis
          : TextOverflow.clip,
    );
  }
}
