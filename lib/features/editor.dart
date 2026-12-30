import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import '../data/book.dart';
import '../data/sheet.dart';
import '../widgets/sheet_view.dart';
import '../widgets/design.dart';

class Editor extends ConsumerStatefulWidget {
  final String? id;
  final String group;
  const Editor(this.id, this.group, {super.key});
  @override
  ConsumerState<Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<Editor> {
  late final Song? original;
  final title = TextEditingController(),
      artist = TextEditingController(),
      chart = TextEditingController();
  late String level, group;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    original = ref.read(library)[widget.id];
    title.text = original?.title ?? '';
    artist.text = original?.artist ?? '';
    chart.text = original?.chart ?? '';
    level = original?.level ?? levels.first;
    group = original?.group ?? widget.group;
  }

  @override
  void dispose() {
    title.dispose();
    artist.dispose();
    chart.dispose();
    super.dispose();
  }

  void insert(String snippet) {
    final range = chart.selection;
    final offset = range.isValid ? range.end : chart.text.length;
    final before = chart.text.substring(0, offset);
    final after = chart.text.substring(offset);
    final prefix = before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final value = before + prefix + snippet;
    chart.value = TextEditingValue(
      text: '$value\n$after',
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void preview() {
    try {
      final sheet = readSheet(chart.text);
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => FractionallySizedBox(
          heightFactor: .8,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                heading(
                  title.text.trim().isEmpty ? 'Preview' : title.text.trim(),
                ),
                const SizedBox(height: 12),
                SheetView(sheet),
              ],
            ),
          ),
        ),
      );
    } on FormatException catch (e) {
      inform(context, e.message);
    }
  }

  Future<void> pick() async {
    try {
      // Android document providers do not always map ChordPro extensions to a MIME type.
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      if (result == null || !mounted) return;
      final file = result.files.single;
      if (file.size > 64000 ||
          ![
            'txt',
            'cho',
            'chopro',
            'chordpro',
            'crd',
            'pro',
            'tab',
          ].contains(file.extension?.toLowerCase())) {
        throw const FormatException('Choose a UTF-8 chart file up to 64 KB.');
      }
      final bytes = file.bytes ?? await File(file.path!).readAsBytes();
      if (bytes.length > 64000) throw const FormatException('File too large.');
      final text = normalizeSheet(utf8.decode(bytes));
      final sheet = readSheet(text);
      if (!mounted) return;
      if (chart.text.trim().isNotEmpty) {
        final replace = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Replace the current draft?'),
            content: const Text(
              'The saved chart will stay unchanged until you tap Save on device.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Replace'),
              ),
            ],
          ),
        );
        if (replace != true || !mounted) return;
      }
      if (original == null) {
        if (title.text.trim().isEmpty) {
          final name = sheet.title.isEmpty
              ? file.name.split('.').first
              : sheet.title;
          title.text = name.length > 100 ? name.substring(0, 100) : name;
        }
        if (artist.text.trim().isEmpty && sheet.artist.length <= 100) {
          artist.text = sheet.artist;
        }
      }
      chart.text = text;
    } on FormatException catch (e) {
      if (mounted) inform(context, e.message);
    } catch (_) {
      if (mounted) {
        inform(context, 'Could not open that chart. Try a UTF-8 text file.');
      }
    }
  }

  Future<void> save() async {
    if (title.text.trim().isEmpty) {
      inform(context, 'Give your song a title.');
      return;
    }
    setState(() => busy = true);
    try {
      final text = normalizeSheet(chart.text);
      readSheet(text);
      final id = original?.id ?? 'my:${DateTime.now().microsecondsSinceEpoch}';
      final s = Song(
        id,
        title.text.trim(),
        artist.text.trim().isEmpty ? 'My song' : artist.text.trim(),
        group,
        original?.cover ?? ref.read(library).length % 4,
        favorite: original?.favorite ?? false,
        level: level,
        chart: text,
      );
      await ref.read(library.notifier).save(s);
      if (mounted) context.pop(id);
    } on FormatException catch (e) {
      if (mounted) inform(context, e.message);
    } catch (_) {
      if (mounted) {
        inform(context, 'Could not save. Your edits are still here.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = original == null || original!.custom;
    return Scaffold(
      appBar: AppBar(
        title: Text(original == null ? 'Add song' : 'Edit chart'),
        actions: [
          IconButton(
            tooltip: 'Import chart',
            onPressed: busy ? null : pick,
            icon: const Icon(Icons.file_open_outlined),
          ),
          IconButton(
            tooltip: 'Preview',
            onPressed: preview,
            icon: const Icon(Icons.visibility_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editable) ...[
              TextField(
                controller: title,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: artist,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Artist (optional)',
                ),
              ),
              SegmentedButton<String>(
                segments: [
                  for (final g in groups)
                    ButtonSegment(value: g, label: Text(g)),
                ],
                selected: {group},
                onSelectionChanged: (s) => setState(() => group = s.first),
              ),
            ] else
              heading(original!.title),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final l in levels)
                  ChoiceChip(
                    label: Text(l),
                    selected: level == l,
                    onSelected: (_) => setState(() => level = l),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Type plain chords or place [chords] before the words you sing. Import .cho, .chopro, .chordpro, .pro, .crd, .tab or .txt.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: chart,
              minLines: 5,
              maxLines: 12,
              maxLength: 16000,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
              decoration: const InputDecoration(
                labelText: 'Lyrics, chords and tabs',
                alignLabelWithHint: true,
                hintText: '[C]Under the [Am]moon',
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label: const Text('+ Strum'),
                  onPressed: () => insert('{strum: D - D U D - D U}'),
                ),
                ActionChip(
                  label: const Text('+ Tab'),
                  onPressed: () => insert(
                    '{sot}\nA|--------|\nE|--------|\nC|--------|\nG|--------|\n{eot}',
                  ),
                ),
                ActionChip(
                  label: const Text('+ Chorus'),
                  onPressed: () => insert('{soc}\n\n{eoc}'),
                ),
              ],
            ),
            const Text(
              'Replace dashes with fret numbers. Keep all four tab lines the same width.',
            ),
            TextButton.icon(
              onPressed: preview,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Preview sheet'),
            ),
            FilledButton(
              onPressed: busy ? null : save,
              child: const Text('Save on device'),
            ),
          ],
        ),
      ),
    );
  }
}
