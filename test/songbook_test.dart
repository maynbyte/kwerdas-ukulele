import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kwerdas/data/chords.dart';
import 'package:kwerdas/data/book.dart';
import 'package:kwerdas/main.dart';

void main() {
  final songs = catalog(File('assets/songs.txt').readAsStringSync());
  final original = {for (final s in songs) s.id: s};
  test('All catalog IDs are unique, beginner drills are playable', () {
    expect(original.length, songs.length);
    for (final group in groups) {
      expect(songs.where((s) => s.group == group && !s.bundled).length, 101);
    }
    for (final drill in drills) {
      expect(parseChart(drill.chart), isNotEmpty);
    }
  });
  test('132 diagrams contain the complete chord in GCEA tuning', () {
    expect(shapes.length, 132);
    for (final entry in shapes.entries) {
      final match = chordPattern.firstMatch(entry.key)!;
      final tones = intervals[match[2] ?? '']!
          .map((n) => (n + notes.indexOf(match[1]!)) % 12)
          .toSet();
      final frets = entry.value;
      expect(
        {for (int i = 0; i < 4; i++) (tuning[i] + frets[i]) % 12},
        tones,
        reason: entry.key,
      );
      expect(transpose(transpose(entry.key, 7)!, -7), entry.key);
    }
  });
  test('Parses flats, rejects unsupported notation', () {
    expect(parseChart('Db | Am7, [G] F C'), [
      ['C#', 'Am7', 'G', 'F'],
      ['C'],
    ]);
    expect(() => parseChart('C xyz'), throwsFormatException);
    expect(() => parseChart('  '), throwsFormatException);
  });
  test('Database restart, backup round trip and failed restore', () async {
    final dir = await Directory.systemTemp.createTemp('kwerdas');
    final file = File('${dir.path}/test.sqlite');
    final db = LocalDatabase(NativeDatabase(file));
    final book = Library(db, original);
    await book.save(
      songs.firstWhere((s) => !s.bundled).update(favorite: true, chart: 'Dm C'),
    );
    await book.save(
      const Song('my:1', 'Test', 'Me', 'International', 2, chart: 'Am G'),
    );
    final backup = book.export();
    await db.close();
    final second = LocalDatabase(NativeDatabase(file));
    final restored = mergeBook(original, await second.read());
    expect(restored[songs.firstWhere((s) => !s.bundled).id]!.favorite, isTrue);
    expect(restored['my:1']!.chart, 'Am G');
    final copy = Library(second, original);
    await copy.restore(backup);
    expect(copy.export(), backup);
    await expectLater(
      copy.restore(backup.replaceFirst('Dm C', 'INVALID')),
      throwsFormatException,
    );
    expect(copy.export(), backup);
    await second.close();
    await dir.delete(recursive: true);
  });
  testWidgets(
    'Offline catalog, search, chord, practice and transpose on small screens',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = LocalDatabase(NativeDatabase.memory());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [library.overrideWith((ref) => Library(db, original))],
          child: const Kwerdas(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Multo');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Multo'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Multo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add or import chart'));
      await tester.tap(find.text('Add or import chart'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        '{strum: D U}\n[C]Go [Am]home',
      );
      await tester.tap(find.byTooltip('Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Strumming'), findsOneWidget);
      expect(find.text('home'), findsOneWidget);
      await tester.tapAt(const Offset(20, 30));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save on device'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save on device'));
      await tester.pumpAndSettle();
      expect(find.text('Am'), findsOneWidget);
      await tester.tap(find.byTooltip('Add favorite'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Multo');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Multo'), findsOneWidget);
      await tester.tap(find.text('Songs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('International'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Djo');
      await tester.pumpAndSettle();
      expect(find.text('End of Beginning'), findsOneWidget);
      await tester.tap(find.text('Chords'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ring finger'), findsOneWidget);
      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Up a semitone'));
      await tester.pumpAndSettle();
      expect(find.text('C#'), findsWidgets);
      await tester.tap(find.text('C#').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('0 means'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );
}
