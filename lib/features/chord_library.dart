import 'package:flutter/material.dart';
import '../data/chords.dart';
import '../widgets/design.dart';

class Fretboard extends CustomPainter {
  final List<int> frets;
  final Color color;
  Fretboard(this.frets, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 5, gap = step * .92, top = step * .92;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final max = frets.reduce((a, b) => a > b ? a : b);
    final start = max <= 4 ? 1 : max - 3;
    void label(String s, double x, double y) {
      final t = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: step * .30,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(x - t.width / 2, y - t.height / 2));
    }

    for (int i = 0; i < 5; i++) {
      final y = top + i * gap;
      paint.strokeWidth = i == 0 && start == 1 ? 7 : 2;
      canvas.drawLine(Offset(step, y), Offset(4 * step, y), paint);
    }
    if (start > 1) label('$start', step * .44, top + gap * .5);
    for (int i = 0; i < 4; i++) {
      final x = (i + 1) * step;
      label('GCEA'[i], x, step * .23);
      canvas.drawLine(Offset(x, top), Offset(x, top + 4 * gap), paint);
      if (frets[i] == 0) {
        canvas.drawCircle(
          Offset(x, step * .62),
          step * .09,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = color,
        );
      } else {
        canvas.drawCircle(
          Offset(x, top + (frets[i] - start + .5) * gap),
          step * .207,
          Paint()..color = orange,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Fretboard old) => old.frets != frets || old.color != color;
}

class Diagram extends StatelessWidget {
  final String name;
  const Diagram(this.name, {super.key});
  @override
  Widget build(BuildContext context) {
    final f = shapes[name]!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        heading(name, size: 36),
        const SizedBox(height: 10),
        Semantics(
          label: '$name, frets on G C E A: ${f.join(", ")}',
          child: CustomPaint(
            size: const Size(232, 220),
            painter: Fretboard(f, Theme.of(context).colorScheme.primary),
          ),
        ),
        Text(
          'G   C   E   A     •     ${f.join("   ")}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          name == 'C'
              ? 'Ring finger on the A string, 3rd fret.'
              : '0 means play the string open.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class ChordLibrary extends StatefulWidget {
  const ChordLibrary({super.key});
  @override
  State<ChordLibrary> createState() => _ChordLibraryState();
}

class _ChordLibraryState extends State<ChordLibrary> {
  String root = 'C', quality = '';
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
    children: [
      Diagram(root + quality),
      const Divider(),
      for (final options in [notes, intervals.keys.toList()]) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: heading(
            options == notes ? 'Root note' : 'Chord type',
            size: 20,
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
            for (final value in options)
              ChoiceChip(
                showCheckmark: false,
                label: Text(
                  value.isEmpty
                      ? 'Major'
                      : value == 'm'
                      ? 'Minor'
                      : value,
                ),
                selected: (options == notes ? root : quality) == value,
                onSelected: (_) => setState(() {
                  if (options == notes) {
                    root = value;
                  } else {
                    quality = value;
                  }
                }),
              ),
          ],
        ),
      ],
    ],
  );
}
