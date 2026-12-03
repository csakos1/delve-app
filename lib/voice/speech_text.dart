/// An answer cut up for the phone's own voice when the computer cannot
/// prepare it (V3c: a server older than API 31, no connection) – the
/// backend's `speech_text.py` simplified: a code block or a table becomes
/// one sentence, the Markdown marks go, links say their text, the text is
/// cut into sentences and those into segments of about [kSpeechSegment]
/// characters, the first segment the first sentence alone (the voice starts
/// early). After about [kSpeechReadMax] characters a last sentence says the
/// rest is on the screen. Numbers stay digits: the phone's voice reads them.
library;

const int kSpeechSegment = 200;
const int kSpeechReadMax = 1500;

const String kSpeechCode = 'A kódot a képernyőn látod.';
const String kSpeechTable = 'A táblázatot a képernyőn látod.';
const String kSpeechRest = 'A többit a képernyőn látod.';
const String _link = 'a link';
const String _longCode = 'a képernyőn látható szöveg';
const int _inlineCodeMax = 48;

final _fence = RegExp(r'^\s{0,3}(`{3,}|~{3,})');
final _tableRow = RegExp(r'^\s*\|');
final _rule = RegExp(r'^\s{0,3}([-*_])(\s*\1){2,}\s*$');
final _heading = RegExp(r'^\s{0,3}#{1,6}\s+');
final _quote = RegExp(r'^\s{0,3}>\s?');
final _item = RegExp(r'^\s*(?:[-*+]|\d{1,3}[.)])\s+(?:\[[ xX]\]\s+)?');

final _image = RegExp(r'!\[[^\]]*\]\([^)]*\)');
final _linkText = RegExp(r'\[([^\]]+)\]\([^)]*\)');
final _autolink = RegExp(r'<(?:https?://|mailto:)[^>]+>');
final _url = RegExp(r'\bhttps?://\S+');
final _code = RegExp(r'`+([^`]+)`+');
final _tag = RegExp(r'</?[A-Za-z][^>]*>');
final _strong = RegExp(r'(\*\*|__)(.+?)\1');
final _emStar = RegExp(r'(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])');
final _emUnder = RegExp(r'(?<![\w_])_(?!\s)(.+?)(?<!\s)_(?![\w_])');
final _strike = RegExp(r'~~(.+?)~~');
final _escape = RegExp(r'\\([\\`*_{}\[\]()#+\-.!|>~])');
final _spaces = RegExp(r'\s+');
final _sentenceEnd = RegExp(r'(?:(?<=[.!?…])|(?<=[.!?…]["”»)]))\s+(?=\S)');
final _closedEnd = RegExp(r'[.!?…:;]["”»)]*$');

/// [markdown] as the phone's voice reads it: the segments in order (empty:
/// nothing to say).
List<String> speechSegments(
  String markdown, {
  int readMax = kSpeechReadMax,
  int segmentChars = kSpeechSegment,
}) {
  final said = <String>[];
  for (final block in _blocks(markdown)) {
    final spoken = block == kSpeechCode || block == kSpeechTable
        ? block
        : _inline(block);
    if (spoken.isEmpty) continue;
    said.addAll(_sentences(_closed(spoken)));
  }
  final segments = <String>[];
  var total = 0;
  var cut = false;
  for (final sentence in said) {
    for (final piece in _splitLong(sentence, segmentChars)) {
      if (total + piece.length > readMax && segments.isNotEmpty) {
        cut = true;
        break;
      }
      total += piece.length + 1;
      if (segments.length > 1 &&
          segments.last.length + 1 + piece.length <= segmentChars) {
        segments.last = '${segments.last} $piece'; // the first stays alone
      } else {
        segments.add(piece);
      }
    }
    if (cut) break;
  }
  if (cut) segments.add(kSpeechRest);
  return segments;
}

/// The answer's blocks: paragraphs, headings and list items as text (one
/// each), a code block or a table as its sentence.
List<String> _blocks(String markdown) {
  final out = <String>[];
  final para = <String>[];
  void flush() {
    if (para.isNotEmpty) out.add(para.join(' '));
    para.clear();
  }

  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final fence = _fence.firstMatch(line);
    if (fence != null) {
      flush();
      final mark = fence.group(1)!;
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith(mark)) {
        i++;
      }
      out.add(kSpeechCode);
      continue;
    }
    if (_tableRow.hasMatch(line) &&
        i + 1 < lines.length &&
        _tableRow.hasMatch(lines[i + 1])) {
      flush();
      while (i + 1 < lines.length && _tableRow.hasMatch(lines[i + 1])) {
        i++;
      }
      out.add(kSpeechTable);
      continue;
    }
    if (line.trim().isEmpty || _rule.hasMatch(line)) {
      flush();
      continue;
    }
    if (_heading.hasMatch(line)) {
      flush();
      out.add(line.replaceFirst(_heading, '').replaceAll(RegExp(r'#+$'), ''));
      continue;
    }
    var text = line.replaceFirst(_quote, '');
    if (_item.hasMatch(text)) {
      flush();
      text = text.replaceFirst(_item, '');
    }
    para.add(text.trim());
  }
  flush();
  return out;
}

/// One block's text without its marks.
String _inline(String text) {
  var s = text
      .replaceAll(_image, ' ')
      .replaceAllMapped(_linkText, (m) => m[1]!)
      .replaceAll(_autolink, _link)
      .replaceAll(_url, _link)
      .replaceAllMapped(_code, (m) {
        final code = m[1]!.trim();
        return code.length > _inlineCodeMax ? _longCode : code;
      })
      .replaceAll(_tag, ' ');
  for (final mark in [_strong, _strike]) {
    s = s.replaceAllMapped(mark, (m) => m[m.groupCount]!);
  }
  s = s
      .replaceAllMapped(_emStar, (m) => m[1]!)
      .replaceAllMapped(_emUnder, (m) => m[1]!)
      .replaceAllMapped(_escape, (m) => m[1]!)
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
  return s.replaceAll(_spaces, ' ').trim();
}

/// A block ends with a full stop unless it has its own.
String _closed(String text) => _closedEnd.hasMatch(text) ? text : '$text.';

List<String> _sentences(String text) => [
  for (final s in text.split(_sentenceEnd))
    if (s.trim().isNotEmpty) s.trim(),
];

/// A sentence longer than [limit]: cut after `;`, then `,`, then before
/// ` – `, then at spaces; a word longer than that in pieces.
List<String> _splitLong(String sentence, int limit) {
  if (sentence.length <= limit) return [sentence];
  for (final (sep, keep) in const [('; ', ';'), (', ', ','), (' – ', ' –')]) {
    final parts = sentence.split(sep);
    if (parts.length > 1) {
      final pieces = [
        for (final p in parts.take(parts.length - 1)) '$p$keep',
        parts.last,
      ];
      return [
        for (final chunk in _pack(pieces, limit)) ..._splitLong(chunk, limit),
      ];
    }
  }
  return [
    for (final chunk in _pack(sentence.split(' '), limit))
      for (var i = 0; i < chunk.length; i += limit)
        chunk.substring(i, i + limit > chunk.length ? chunk.length : i + limit),
  ];
}

List<String> _pack(List<String> pieces, int limit) {
  final out = <String>[];
  for (final piece in pieces) {
    if (out.isNotEmpty && out.last.length + 1 + piece.length <= limit) {
      out.last = '${out.last} $piece';
    } else {
      out.add(piece);
    }
  }
  return out;
}
