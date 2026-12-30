import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kwerdas/data/book.dart';
import 'package:kwerdas/data/sheet.dart';
import 'package:kwerdas/widgets/sheet_view.dart';

const tab = 'A|--3-|\nE|-0--|\nC|0---|\nG|----|';
const sample =
    '''{t: Night}
{artist: Sample}
{tempo: 76}
{c: Strum: D - U X}
{soc}
[C]Hi [Am]again
{eoc}
{sot}
$tab
{eot}''';

void main() {
  test('Two complete offline songs per category', () {
    for (final category in groups) {
      expect(starters.where((s) => s.group == category), hasLength(2));
    }
    for (final song in starters) {
      final sheet = readSheet(song.chart);
      expect(sheet.blocks.whereType<LyricLine>(), isNotEmpty);
      expect(sheet.blocks.whereType<Strum>(), isNotEmpty);
      expect(sheet.hasTabs && sheet.hasChords, isTrue);
    }
  });

  test('Parses ChordPro, Windows line endings, tabs and v1 rows', () {
    final sheet = readSheet('\uFEFF${sample.replaceAll('\n', '\r\n')}');
    expect([sheet.title, sheet.artist, sheet.tempo], ['Night', 'Sample', 76]);
    expect(sheet.blocks.whereType<Strum>().single.pattern, '↓ - ↑ ×');
    expect(sheet.blocks.whereType<Caption>().single.text, 'Chorus');
    expect(sheet.blocks.whereType<LyricLine>().single.phrases.first, (
      chord: 'C',
      words: 'Hi ',
    ));
    expect(sheet.blocks.whereType<Tablature>().single.text, tab);
    final reversed = readSheet(tab.split('\n').reversed.join('\n'));
    expect((reversed.blocks.single as Tablature).text, tab);
    expect(reversed.hasChords, isFalse);
    expect((readSheet('C|Am|F|G').blocks.single as ChordRow).chords, [
      'C',
      'Am',
      'F',
      'G',
    ]);
  });

  test('Rejects broken chords, mismatched blocks and uneven strings', () {
    for (final value in [
      '[Cmissing',
      '[Z]hi',
      '{soc}\nC\n{eov}',
      '{tempo: 165}\nC',
      '{strum: XYZ}\nC',
      '{sot}\n$tab',
      tab.replaceFirst('3', '33'),
      tab.replaceFirst('C|', 'E|'),
      '{title: empty}',
      '{sov}\nC',
      'A|--0|\nE|---|',
    ]) {
      expect(() => readSheet(value), throwsFormatException, reason: value);
    }
  });

  test('Reads v1 backups and restores mixed charts from SQLite', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    final base = {for (final s in starters) s.id: s};
    final book = Library(db, base);
    const song = Song('my:7', 'Test', 'Me', 'OPM', 1, chart: 'C Am');
    await book.restore(
      jsonEncode({
        'kwerdas': 1,
        'songs': [song.toMap()],
      }),
    );
    expect(mergeBook(base, await db.read())[song.id]!.chart, 'C Am');
    await book.save(song.update(chart: sample));
    await book.save(starters.first.update(favorite: true));
    final exported = book.export();
    await db.close();
    final second = LocalDatabase(NativeDatabase.memory());
    addTearDown(second.close);
    await Library(second, base).restore(exported);
    final result = mergeBook(base, await second.read());
    expect(result[song.id]!.chart, sample);
    expect(result[starters.first.id]!.favorite, isTrue);
  });

  testWidgets('Chords stay above words, transpose and open diagrams', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SheetView(readSheet(sample), steps: 1),
          ),
        ),
      ),
    );
    final chord = find.text('C#');
    final offset = t.getTopLeft(chord);
    final words = t.getTopLeft(find.text('Hi '));
    expect(offset.dx, words.dx);
    expect(offset.dy, lessThan(words.dy));
    expect(find.text(tab), findsOneWidget);
    await t.tap(chord);
    await t.pumpAndSettle();
    expect(find.textContaining('0 means'), findsOneWidget);
  });
}
