import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import '../data/book.dart';
import '../data/chords.dart';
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

  Future<void> pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: ['txt'],
      );
      if (result == null || !mounted) return;
      final bytes = result.files.single.bytes;
      if (bytes == null || bytes.length > 64000) throw const FormatException();
      final text = utf8.decode(bytes);
      parseChart(text);
      chart.text = text;
    } catch (_) {
      if (mounted) {
        inform(
          context,
          'Choose a small UTF-8 text file containing chord names only.',
        );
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
      final text = parseChart(
        chart.text,
      ).map((row) => row.join(' ')).join('\n');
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
      appBar: AppBar(title: Text(original == null ? 'Add song' : 'Edit chart')),
      body: ListView(
        padding: const EdgeInsets.all(20),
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
              decoration: const InputDecoration(labelText: 'Artist (optional)'),
            ),
            SegmentedButton<String>(
              segments: [
                for (final g in groups) ButtonSegment(value: g, label: Text(g)),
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
            'Separate chords with spaces. Start a new line for a new row. Up to four chords fit on each row.',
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
              labelText: 'Your chords',
              alignLabelWithHint: true,
              hintText: 'C  Am  C  Am',
            ),
          ),
          const Text(
            'Supported: major, m, 7, maj7, m7, sus2, sus4, dim, aug, 6, dim7. Use # or b for accidentals.',
          ),
          TextButton.icon(
            onPressed: pick,
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Import chart (.txt)'),
          ),
          FilledButton(
            onPressed: busy ? null : save,
            child: const Text('Save on device'),
          ),
        ],
      ),
    );
  }
}
