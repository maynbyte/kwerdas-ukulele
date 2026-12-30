import 'chords.dart';

sealed class Block {
  const Block();
}

class ChordRow extends Block {
  final List<String> chords;
  const ChordRow(this.chords);
}

typedef Phrase = ({String? chord, String words});

class LyricLine extends Block {
  final List<Phrase> phrases;
  const LyricLine(this.phrases);
}

class Tablature extends Block {
  final String text;
  const Tablature(this.text);
}

class Caption extends Block {
  final String text;
  final bool section;
  const Caption(this.text, {this.section = false});
}

class Strum extends Block {
  final String pattern;
  const Strum(this.pattern);
}

class Sheet {
  final List<Block> blocks;
  final String title, artist;
  final int? tempo;
  final bool hasTabs, hasChords;
  const Sheet(
    this.blocks, {
    this.title = '',
    this.artist = '',
    this.tempo,
    this.hasTabs = false,
    this.hasChords = false,
  });
}

final _directive = RegExp(r'^\{([\w-]+)(?:\s*:\s*(.*))?\}$');
final _stringLine = RegExp(r'^([GCEA])\s*\|(.*)$', caseSensitive: false);
final _tabStart = RegExp(r'^[GA]\s*\|\s*[-0-9xX]', caseSensitive: false);
final _brackets = RegExp(r'\[([^\[\]]*)\]');
final _stroke = RegExp(r'^[dDuUxX↓↑×\s|.\-]+$');
String normalizeSheet(String source) => source
    .replaceFirst(RegExp('^\uFEFF'), '')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .trim();

/// Parse a chart without modifying the source. Plain text charts keep v1 rules.
Sheet readSheet(String source) {
  final raw = normalizeSheet(source);
  if (raw.length > 16000) {
    throw const FormatException('Use up to 16,000 characters.');
  }
  if (!raw.contains(
    RegExp(r'[\[\]{}]|^[GgAa]\s*\|\s*[-0-9xX]', multiLine: true),
  )) {
    return Sheet(parseChart(raw).map(ChordRow.new).toList(), hasChords: true);
  }
  final lines = raw.split('\n');
  final blocks = <Block>[];
  var title = '', artist = '';
  int? tempo;
  var hasChords = false, hasTabs = false, inTab = false;
  var tabCount = 0;
  String? section;
  int i = 0;
  Never fail(String message) =>
      throw FormatException('Line ${i + 1}: $message');
  void add(Block block) {
    if (blocks.length >= 400) fail('Use up to 400 rows.');
    blocks.add(block);
  }

  void strum(String value) {
    if (value.length > 100 ||
        !_stroke.hasMatch(value) ||
        !value.contains(RegExp('[dDuU↓↑]'))) {
      fail('Use D and U for strokes, X for a mute and - for a rest.');
    }
    add(
      Strum(
        value
            .toUpperCase()
            .replaceAll('D', '↓')
            .replaceAll('U', '↑')
            .replaceAll('X', '×'),
      ),
    );
  }

  for (; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final directive = _directive.firstMatch(line);
    if (directive != null) {
      final name = directive[1]!.toLowerCase();
      final value = directive[2]?.trim() ?? '';
      if (inTab && !['eot', 'end_of_tab'].contains(name)) {
        fail('Close the tab with {eot}.');
      }
      switch (name) {
        case 'title':
        case 't':
          title = value;
        case 'artist':
        case 'a':
          artist = value;
        case 'subtitle':
        case 'st':
        case 'comment':
        case 'c':
          if (RegExp(
            r'^strum(?:ming)?\s*:',
            caseSensitive: false,
          ).hasMatch(value)) {
            strum(value.substring(value.indexOf(':') + 1).trim());
          } else if (value.isNotEmpty) {
            add(Caption(value));
          }
        case 'strum':
        case 'strumming':
          strum(value);
        case 'tempo':
          tempo = int.tryParse(value);
          if (tempo == null || tempo < 40 || tempo > 160) {
            fail('Tempo must be 40–160 BPM.');
          }
        case 'capo':
        case 'time':
          add(Caption('${name == 'capo' ? 'Capo' : 'Time'} $value'));
        case 'key':
          if (transpose(value, 0) == null) fail('Unsupported key.');
          add(Caption('Original key · $value'));
        case 'sot':
        case 'start_of_tab':
          inTab = true;
          tabCount = 0;
        case 'eot':
        case 'end_of_tab':
          if (!inTab || tabCount == 0) {
            fail('Expected a four-string tab before {eot}.');
          }
          inTab = false;
        case 'soc':
        case 'start_of_chorus':
        case 'sov':
        case 'start_of_verse':
        case 'sob':
        case 'start_of_bridge':
          if (section != null) fail('Close the previous section first.');
          section = switch (name) {
            'soc' || 'start_of_chorus' => 'Chorus',
            'sov' || 'start_of_verse' => 'Verse',
            _ => 'Bridge',
          };
          add(Caption(value.isEmpty ? section : value, section: true));
        case 'eoc':
        case 'end_of_chorus':
        case 'eov':
        case 'end_of_verse':
        case 'eob':
        case 'end_of_bridge':
          final expected = switch (name) {
            'eoc' || 'end_of_chorus' => 'Chorus',
            'eov' || 'end_of_verse' => 'Verse',
            _ => 'Bridge',
          };
          if (section != expected) fail('Mismatched end of section.');
          section = null;
        default:
          fail('Unsupported directive {$name}.');
      }
      continue;
    }
    if (inTab || _tabStart.hasMatch(line)) {
      final rows = <String>[];
      for (int k = 0; k < 4; k++) {
        final match = i + k < lines.length
            ? _stringLine.firstMatch(lines[i + k].trim())
            : null;
        if (match == null) fail('Use four tab lines starting A| E| C| G|.');
        final body = match[2]!;
        if (body.isEmpty ||
            body.length > 512 ||
            !RegExp(r'^[0-9\- |xXhHpPbBrRsS~/\\.()^]+$').hasMatch(body)) {
          fail('Check tab characters and length (512 columns max).');
        }
        rows.add('${match[1]!.toUpperCase()}|$body');
      }
      final order = rows.map((r) => r[0]).join();
      if (order != 'AECG' && order != 'GCEA') {
        fail('Use A E C G or G C E A order.');
      }
      if (rows.map((r) => r.length).toSet().length != 1) {
        fail('Align all four tab lines to the same width.');
      }
      if (!rows.join().contains(RegExp('[0-9xX]'))) {
        fail('Add fret numbers to the tab.');
      }
      add(Tablature((order == 'AECG' ? rows : rows.reversed).join('\n')));
      i += 3;
      tabCount++;
      hasTabs = true;
      continue;
    }
    if (line.contains(RegExp('[{}]'))) {
      fail('Place each directive on its own line.');
    }
    final marks = _brackets.allMatches(line).toList();
    if (line.replaceAll(_brackets, '').contains(RegExp(r'[\[\]]'))) {
      fail('Check chord brackets.');
    }
    if (marks.isEmpty) {
      final tokens = line.split(RegExp(r'[\s,|]+')).where((s) => s.isNotEmpty);
      if (tokens.isNotEmpty && tokens.every((s) => transpose(s, 0) != null)) {
        for (final row in parseChart(line)) {
          add(ChordRow(row));
        }
        hasChords = true;
      } else {
        add(LyricLine([(chord: null, words: line)]));
      }
      continue;
    }
    if (marks.length > 80) fail('Split this line into shorter lines.');
    final phrases = <Phrase>[];
    if (marks.first.start > 0) {
      phrases.add((chord: null, words: line.substring(0, marks.first.start)));
    }
    for (int j = 0; j < marks.length; j++) {
      final token = marks[j][1]!.trim();
      final chord = transpose(token, 0);
      if (chord == null) {
        fail('Unsupported chord [$token]. Check the chord library.');
      }
      final end = j + 1 < marks.length ? marks[j + 1].start : line.length;
      phrases.add((chord: chord, words: line.substring(marks[j].end, end)));
    }
    hasChords = true;
    if (phrases.every((p) => p.words.trim().isEmpty)) {
      for (final row in parseChart(line)) {
        add(ChordRow(row));
      }
    } else {
      add(LyricLine(phrases));
    }
  }
  if (inTab) throw const FormatException('Close the tab with {eot}.');
  if (section != null) throw FormatException('Close the $section section.');
  if (!hasChords && !hasTabs) {
    throw const FormatException(
      'Add a chord in brackets or a four-string tab.',
    );
  }
  return Sheet(
    blocks,
    title: title,
    artist: artist,
    tempo: tempo,
    hasTabs: hasTabs,
    hasChords: hasChords,
  );
}
