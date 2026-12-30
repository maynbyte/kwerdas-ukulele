import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sheet.dart';

part 'starters.dart';

const groups = ['OPM', 'International'];

class Song {
  final String id, title, artist, group, chart, level;
  final int cover;
  final bool favorite;
  const Song(
    this.id,
    this.title,
    this.artist,
    this.group,
    this.cover, {
    this.favorite = false,
    this.chart = '',
    this.level = 'Easy',
  });
  bool get custom => id.startsWith('my:');
  bool get exercise => group == 'Practice';
  bool get bundled => exercise || id.startsWith('starter:');
  Song update({String? chart, bool? favorite, String? level}) => Song(
    id,
    title,
    artist,
    group,
    cover,
    chart: chart ?? this.chart,
    favorite: favorite ?? this.favorite,
    level: level ?? this.level,
  );
  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'artist': artist,
    'group': group,
    'cover': cover,
    'chart': chart,
    'favorite': favorite,
    'level': level,
  };
}

const levels = ['Easy', 'Medium', 'Hard'];
const drills = [
  Song(
    'drill:1',
    'First changes',
    'Switch slowly. Keep your fingers close.',
    'Practice',
    1,
    chart: 'C Am C Am\nAm C Am C\nC C Am Am\nC Am Am C',
  ),
  Song(
    'drill:2',
    'Island warm-up',
    'Try four steady downstrokes per chord.',
    'Practice',
    2,
    chart: 'F C F C\nC G7 C G7\nF G7 F C\nG7 C F C',
  ),
  Song(
    'drill:3',
    'Seventh heaven',
    'Listen for the change in color.',
    'Practice',
    3,
    level: 'Medium',
    chart: 'C Cmaj7 C7 C6\nF Fmaj7 F7 F6\nG Gmaj7 G7 G6\nF6 G7 Cmaj7 C',
  ),
  Song(
    'drill:4',
    'Shape shift',
    'Move a compact shape up the neck.',
    'Practice',
    0,
    level: 'Hard',
    chart: 'Bb B C C#\nD Eb E F\nF E Eb D\nC# C B Bb',
  ),
];
List<Song> catalog(String source) {
  final list = <Song>[];
  var group = '';
  for (final line in const LineSplitter().convert(source)) {
    if (line.trim().isEmpty) continue;
    if (groups.contains(line)) {
      group = line;
      continue;
    }
    final row = line.split('|');
    for (final title in row.skip(1)) {
      list.add(
        Song(
          'hit:$group:${row.first}:$title',
          title,
          row.first,
          group,
          list.length % 4,
        ),
      );
    }
  }
  return [...starters, ...list, ...drills];
}

class LocalDatabase extends GeneratedDatabase {
  LocalDatabase(super.executor);
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => customStatement(
      'CREATE TABLE book (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
    ),
  );
  Future<void> put(Song s) => customStatement(
    'INSERT OR REPLACE INTO book VALUES (?,?)',
    [s.id, jsonEncode(s.toMap())],
  );
  Future<void> remove(String id) =>
      customStatement('DELETE FROM book WHERE id=?', [id]);
  Future<List<dynamic>> read() async => (await customSelect(
    'SELECT payload FROM book',
  ).get()).map((r) => jsonDecode(r.read<String>('payload'))).toList();
}

Map<String, Song> mergeBook(Map<String, Song> base, List<dynamic> rows) {
  if (rows.length > 3000) throw const FormatException('Backup too large');
  final result = {...base};
  for (final item in rows) {
    final m = item as Map<String, dynamic>;
    final id = m['id'] as String;
    final chart = m['chart'] as String;
    if (chart.isNotEmpty) readSheet(chart);
    final level = m['level'] as String;
    if (!levels.contains(level)) {
      throw const FormatException('Unknown difficulty');
    }
    Song? song = result[id];
    if (RegExp(r'^my:[0-9]{1,24}$').hasMatch(id)) {
      final title = m['title'] as String, artist = m['artist'] as String;
      if (title.trim().isEmpty ||
          title.length > 100 ||
          artist.length > 100 ||
          !groups.contains(m['group']) ||
          chart.isEmpty) {
        throw const FormatException('Invalid personal song');
      }
      song = Song(id, title, artist, m['group'], (m['cover'] as int) % 4);
    }
    if (song == null) throw const FormatException('Unknown song');
    result[id] = song.update(
      chart: song.bundled ? null : chart,
      level: song.bundled ? null : level,
      favorite: m['favorite'] as bool,
    );
  }
  return result;
}

class Library extends StateNotifier<Map<String, Song>> {
  final LocalDatabase db;
  Library(this.db, super.state);
  Future<void> save(Song s) async {
    await db.put(s);
    state = {...state, s.id: s};
  }

  Future<void> delete(Song s) async {
    if (!s.custom) return;
    await db.remove(s.id);
    state = {...state}..remove(s.id);
  }

  String export() => jsonEncode({
    'kwerdas': 2,
    'songs': state.values
        .where(
          (s) => s.favorite || s.custom || (!s.bundled && s.chart.isNotEmpty),
        )
        .map((s) => s.toMap())
        .toList(),
  });
  Future<void> restore(String text) async {
    final data = jsonDecode(text);
    if (![1, 2].contains(data['kwerdas'])) throw const FormatException();
    final rows = data['songs'] as List;
    final next = mergeBook(state, rows);
    await db.transaction(() async {
      for (final row in rows) {
        await db.put(next[row['id']]!);
      }
    });
    state = next;
  }
}

final library = StateNotifierProvider<Library, Map<String, Song>>(
  (ref) => throw UnimplementedError(),
);
final dark = StateProvider<bool>((ref) => false);
Future<(Library, bool)> loadBook() async {
  final root = await getApplicationSupportDirectory();
  final db = LocalDatabase(NativeDatabase(File('${root.path}/book.sqlite')));
  final list = catalog(await rootBundle.loadString('assets/songs.txt'));
  final data = mergeBook({for (final s in list) s.id: s}, await db.read());
  return (
    Library(db, data),
    (await SharedPreferences.getInstance()).getBool('dark') ?? false,
  );
}
