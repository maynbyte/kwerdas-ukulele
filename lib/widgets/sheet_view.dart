import 'package:flutter/material.dart';
import '../data/chords.dart';
import '../data/sheet.dart';
import '../features/chord_library.dart';

class SheetView extends StatelessWidget {
  final Sheet sheet;
  final int steps;
  final VoidCallback? beforeDiagram;
  const SheetView(this.sheet, {super.key, this.steps = 0, this.beforeDiagram});

  void showChord(BuildContext context, String chord) {
    beforeDiagram?.call();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: SizedBox(width: double.infinity, child: Diagram(chord)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget cell(String name) {
      final chord = transpose(name, steps)!;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: FilledButton.tonal(
            onPressed: () => showChord(context, chord),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: FittedBox(
              child: Text(
                chord,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget phrase(Phrase part) {
      final chord = part.chord == null ? null : transpose(part.chord!, steps);
      // One flow item per chord and its attached words keeps the pair together
      // even when a phone wraps the line at a large text scale.
      return InkWell(
        onTap: chord == null ? null : () => showChord(context, chord),
        borderRadius: BorderRadius.circular(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 3),
              child: Text(
                chord ?? ' ',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: colors.primary,
                ),
              ),
            ),
            Text(
              part.words,
              style: const TextStyle(fontSize: 18, height: 1.32),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sheet.hasTabs && steps != 0)
          const Text(
            'Only chord names change. Tabs stay in the original key.',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        for (final block in sheet.blocks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: switch (block) {
              ChordRow(:final chords) => Row(
                children: [
                  for (final name in chords) cell(name),
                  for (int i = chords.length; i < 4; i++)
                    const Expanded(child: SizedBox()),
                ],
              ),
              LyricLine(:final phrases) =>
                phrases.any((p) => p.chord != null)
                    ? Wrap(
                        runSpacing: 6,
                        children: phrases.map(phrase).toList(),
                      )
                    : Text(
                        phrases.single.words,
                        style: const TextStyle(fontSize: 18),
                      ),
              Caption(:final text, :final section) => Padding(
                padding: EdgeInsets.only(top: section ? 12 : 4),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: section ? 19 : 14,
                    color: section ? colors.primary : colors.onSurfaceVariant,
                    fontWeight: section ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              Strum(:final pattern) => Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .52),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Strumming',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      pattern,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const Text(
                      '↓ Down   ↑ Up   × Mute   – Rest',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Tablature(:final text) => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ukulele tab  ·  Original key',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        text,
                        softWrap: false,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 16,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            },
          ),
      ],
    );
  }
}
