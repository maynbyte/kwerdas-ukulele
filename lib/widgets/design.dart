import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/book.dart';

const orange = Color(0xffea640d);
ThemeData theme(bool night) {
  final color =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff165239),
        brightness: night ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: night ? const Color(0xffa4dfae) : const Color(0xff11472f),
        surface: night ? const Color(0xff12201b) : const Color(0xfffff9ed),
        onSurface: night ? const Color(0xfffff6e7) : const Color(0xff152d21),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: color,
    appBarTheme: AppBarTheme(
      backgroundColor: color.surface,
      foregroundColor: color.primary,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: color.surface,
      indicatorColor: orange.withValues(alpha: 0.18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    ),
  );
}

Widget heading(String text, {double size = 28, Color? color}) => Text(
  text,
  style: TextStyle(
    fontFamily: 'serif',
    fontSize: size,
    fontWeight: FontWeight.w900,
    color: color,
    height: 1.12,
  ),
);

class Cover extends StatelessWidget {
  final int index;
  final double size;
  const Cover(this.index, {super.key, this.size = 54});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size / 6),
      child: OverflowBox(
        maxWidth: size * 2,
        maxHeight: size * 2,
        alignment: Alignment(index.isEven ? -1 : 1, index < 2 ? -1 : 1),
        child: Image.asset(
          'assets/islands.png',
          fit: BoxFit.cover,
          width: size * 2,
          height: size * 2,
        ),
      ),
    ),
  );
}

void inform(BuildContext context, String message) {
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class Heart extends ConsumerWidget {
  final Song song;
  const Heart(this.song, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: song.favorite ? 'Remove favorite' : 'Add favorite',
    icon: Icon(
      song.favorite ? Icons.favorite : Icons.favorite_border,
      color: song.favorite ? orange : Theme.of(context).colorScheme.primary,
    ),
    onPressed: () async {
      try {
        await ref
            .read(library.notifier)
            .save(song.update(favorite: !song.favorite));
      } catch (_) {
        if (context.mounted) inform(context, 'Could not update favorites.');
      }
    },
  );
}
