import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/book.dart';
import '../widgets/design.dart';
import 'chord_library.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  int page = 0;
  String group = 'OPM', query = '', filter = 'All', saved = 'Favorites';
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> settings(String option) async {
    try {
      if (option == 'Theme') {
        final value = !ref.read(dark);
        ref.read(dark.notifier).state = value;
        await (await SharedPreferences.getInstance()).setBool('dark', value);
      } else if (option == 'Export') {
        final bytes = Uint8List.fromList(
          utf8.encode(ref.read(library.notifier).export()),
        );
        final path = await FilePicker.platform.saveFile(
          fileName: 'kwerdas.json',
          bytes: bytes,
        );
        if (path != null && mounted) inform(context, 'Songbook exported.');
      } else {
        final result = await FilePicker.platform.pickFiles(withData: true);
        if (result == null || !mounted) return;
        final file = result.files.single;
        if (file.size > 10000000 || file.bytes == null) {
          throw const FormatException();
        }
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Merge this backup?'),
            content: const Text(
              'Matching charts and favorites will be updated. Other songs will stay on this device.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Merge'),
              ),
            ],
          ),
        );
        if (ok == true && mounted) {
          await ref.read(library.notifier).restore(utf8.decode(file.bytes!));
          if (mounted) inform(context, 'Songbook restored.');
        }
      }
    } catch (_) {
      if (mounted) {
        inform(
          context,
          'Could not complete this action. Check the file and try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).colorScheme;
    final songs = ref.watch(library).values.where((s) {
      final inTab = switch (page) {
        0 => s.group == group,
        2 => s.exercise,
        _ => saved == 'Favorites' ? s.favorite : s.custom,
      };
      final match = '${s.title} ${s.artist}'.toLowerCase().contains(
        query.toLowerCase().trim(),
      );
      return inTab &&
          match &&
          (filter == 'All' ||
              (s.chart.isNotEmpty &&
                  (filter == 'With charts' || s.level == filter)));
    }).toList();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(
          children: [
            if (page == 0)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.music_note_rounded, color: orange, size: 31),
              ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: heading(
                  ['Kwerdas', 'Chord library', 'Practice', 'Saved'][page],
                  size: 31,
                  color: palette.primary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (page == 0 || page == 3)
            IconButton(
              tooltip: 'Add song',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () async {
                final id = await context.push<String>('/edit?group=$group');
                if (id != null && context.mounted) {
                  setState(() {
                    page = 3;
                    saved = 'My songs';
                    reset();
                  });
                  context.push('/song?id=${Uri.encodeComponent(id)}');
                }
              },
            ),
          PopupMenuButton<String>(
            tooltip: 'Settings and backup',
            onSelected: settings,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'Theme',
                child: Text(ref.read(dark) ? 'Light mode' : 'Dark mode'),
              ),
              const PopupMenuItem(
                value: 'Export',
                child: Text('Export songbook'),
              ),
              const PopupMenuItem(
                value: 'Restore',
                child: Text('Restore backup'),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: page == 1
              ? const ChordLibrary()
              : CustomScrollView(
                  key: PageStorageKey('$page-$group-$saved-$filter-$query'),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                      sliver: SliverList.list(
                        children: [
                          if (page != 2) ...[
                            TextField(
                              controller: search,
                              onChanged: (v) => setState(() => query = v),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: 'Song or artist',
                                isDense: true,
                                suffixIcon: query.isEmpty
                                    ? null
                                    : IconButton(
                                        onPressed: () => setState(() {
                                          query = '';
                                          search.clear();
                                        }),
                                        icon: const Icon(Icons.close),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SegmentedButton<String>(
                              showSelectedIcon: false,
                              style: SegmentedButton.styleFrom(
                                selectedBackgroundColor: palette.primary,
                                selectedForegroundColor: palette.onPrimary,
                              ),
                              segments: [
                                for (final option
                                    in page == 0
                                        ? groups
                                        : ['Favorites', 'My songs'])
                                  ButtonSegment(
                                    value: option,
                                    label: Text(
                                      option,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                              selected: {page == 0 ? group : saved},
                              onSelectionChanged: (v) => setState(() {
                                if (page == 0) {
                                  group = v.first;
                                } else {
                                  saved = v.first;
                                }
                              }),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (query.isEmpty && page != 3)
                            Container(
                              height: 142,
                              padding: const EdgeInsets.all(18),
                              alignment: Alignment.centerLeft,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(19),
                                image: const DecorationImage(
                                  image: AssetImage('assets/coast.png'),
                                  fit: BoxFit.cover,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: heading(
                                        page == 2
                                            ? 'Practice\ndrills'
                                            : group == 'OPM'
                                            ? 'OPM\nsongs'
                                            : 'Global\nsongs',
                                        color: Colors.white,
                                        size: 31,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.offline_pin_outlined,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Offline',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${songs.length} ${page == 2 ? "exercises" : "songs"}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (v) => setState(() => filter = v),
                                itemBuilder: (_) => [
                                  for (final level in [
                                    'All',
                                    'With charts',
                                    ...levels,
                                  ])
                                    PopupMenuItem(
                                      value: level,
                                      child: Text(level),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.tune, size: 18),
                                      const SizedBox(width: 6),
                                      Text(filter),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (songs.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 42),
                              child: Text(
                                query.isNotEmpty || filter != 'All'
                                    ? 'No matches. Try another search or filter.'
                                    : saved == 'Favorites'
                                    ? 'Tap a heart to keep a song here.'
                                    : 'Tap + to add your first chart.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SliverList.builder(
                      itemCount: songs.length,
                      itemBuilder: (context, i) {
                        final s = songs[i];
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: const EdgeInsets.only(
                                left: 18,
                                right: 8,
                              ),
                              leading: Cover(s.cover),
                              title: Text(
                                s.title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                s.chart.isEmpty
                                    ? '${s.artist}  ·  Add chart'
                                    : '${s.artist}  ·  ${s.level}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (s.chart.isNotEmpty)
                                    Icon(
                                      Icons.library_music_outlined,
                                      color: palette.primary,
                                      size: 19,
                                      semanticLabel: 'Ready to play',
                                    ),
                                  Heart(s),
                                ],
                              ),
                              onTap: () => context.push(
                                '/song?id=${Uri.encodeComponent(s.id)}',
                              ),
                            ),
                            const Divider(height: 1, indent: 18, endIndent: 18),
                          ],
                        );
                      },
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 20)),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: (v) => setState(() {
          page = v;
          reset();
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            label: 'Songs',
          ),
          NavigationDestination(icon: Icon(Icons.grid_4x4), label: 'Chords'),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            label: 'Practice',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            label: 'Saved',
          ),
        ],
      ),
    );
  }

  void reset() {
    query = '';
    search.clear();
    filter = 'All';
  }
}
