const notes = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'];
const equivalents = {
  'Db': 'C#',
  'D#': 'Eb',
  'Gb': 'F#',
  'G#': 'Ab',
  'A#': 'Bb',
  'B#': 'C',
  'Cb': 'B',
  'E#': 'F',
  'Fb': 'E',
};
const intervals = <String, List<int>>{
  '': [0, 4, 7],
  'm': [0, 3, 7],
  '7': [0, 4, 7, 10],
  'maj7': [0, 4, 7, 11],
  'm7': [0, 3, 7, 10],
  'sus2': [0, 2, 7],
  'sus4': [0, 5, 7],
  'dim': [0, 3, 6],
  'aug': [0, 4, 8],
  '6': [0, 4, 7, 9],
  'dim7': [0, 3, 6, 9],
};
const tuning = [7, 0, 4, 9];
final chordPattern = RegExp(
  r'^([A-G][#b]?)(maj7|dim7|sus2|sus4|dim|aug|m7|6|7|m)?$',
);
String? transpose(String token, int steps) {
  final match = chordPattern.firstMatch(token);
  if (match == null) return null;
  final root = match[1]!;
  final n = notes.indexOf(equivalents[root] ?? root);
  return notes[(n + steps) % 12] + (match[2] ?? '');
}

const common = {
  'C': [0, 0, 0, 3],
  'Am': [2, 0, 0, 0],
  'F': [2, 0, 1, 0],
  'G': [0, 2, 3, 2],
  'G7': [0, 2, 1, 2],
  'C7': [0, 0, 0, 1],
  'Dm': [2, 2, 1, 0],
  'A': [2, 1, 0, 0],
  'D': [2, 2, 2, 0],
  'Em': [0, 4, 3, 2],
  'E': [4, 4, 4, 2],
  'B': [4, 3, 2, 2],
  'Bb': [3, 2, 1, 1],
  'Bm': [4, 2, 2, 2],
  'E7': [1, 2, 0, 2],
  'A7': [0, 1, 0, 0],
  'F#m': [2, 1, 2, 0],
  'Gm': [0, 2, 3, 1],
  'Am7': [0, 0, 0, 0],
};
final shapes = <String, List<int>>{
  ...common,
  for (final root in notes)
    for (final suffix in intervals.keys)
      if (!common.containsKey(root + suffix))
        root + suffix: findShape(notes.indexOf(root), intervals[suffix]!),
};
// Choose a compact four-string voicing containing every required pitch class.
List<int> findShape(int root, List<int> offsets) {
  final tones = offsets.map((e) => (root + e) % 12).toSet();
  List<int>? best;
  var score = 1000;
  void visit(List<int> frets, Set<int> played) {
    if (frets.length == 4) {
      if (played.length != tones.length) return;
      final used = frets.where((f) => f > 0).toList()..sort();
      final span = used.isEmpty ? 0 : used.last - used.first;
      if (span > 3) return;
      final cost = (used.isEmpty ? 0 : used.last) * 3 + span * 4 + used.length;
      if (cost < score) {
        best = frets;
        score = cost;
      }
      return;
    }
    for (int f = 0; f <= 12; f++) {
      final pitch = (tuning[frets.length] + f) % 12;
      if (tones.contains(pitch)) visit([...frets, f], {...played, pitch});
    }
  }

  visit([], {});
  return best!;
}

List<List<String>> parseChart(String input) {
  if (input.length > 16000) {
    throw const FormatException('Use up to 16,000 characters.');
  }
  final lines = <List<String>>[];
  for (final raw in input.split('\n')) {
    final line = raw.replaceAll(RegExp(r'[|,\[\]]'), ' ').trim();
    if (line.isEmpty) continue;
    final group = <String>[];
    for (final token in line.split(RegExp(r'\s+'))) {
      final chord = transpose(token, 0);
      if (chord == null) {
        throw FormatException(
          'Unrecognized chord “${token.length > 16 ? token.substring(0, 16) : token}”. Use chord names only.',
        );
      }
      group.add(chord);
      if (group.length == 4) {
        lines.add([...group]);
        group.clear();
      }
    }
    if (group.isNotEmpty) lines.add(group);
    if (lines.length > 200) throw const FormatException('Use up to 200 rows.');
  }
  if (lines.isEmpty) throw const FormatException('Type at least one chord.');
  return lines;
}
