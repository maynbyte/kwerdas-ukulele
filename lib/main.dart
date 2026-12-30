import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'data/book.dart';
import 'widgets/design.dart';
import 'features/home.dart';
import 'features/player.dart';
import 'features/editor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final (book, night) = await loadBook();
    runApp(
      ProviderScope(
        overrides: [
          library.overrideWith((ref) => book),
          dark.overrideWith((ref) => night),
        ],
        child: const Kwerdas(),
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        theme: theme(false),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to open your offline songbook.'),
                TextButton(onPressed: main, child: const Text('Try again')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const Home()),
    GoRoute(
      path: '/song',
      builder: (_, state) => Player(state.uri.queryParameters['id']!),
    ),
    GoRoute(
      path: '/edit',
      builder: (_, state) => Editor(
        state.uri.queryParameters['id'],
        state.uri.queryParameters['group'] ?? 'OPM',
      ),
    ),
  ],
);

class Kwerdas extends ConsumerWidget {
  const Kwerdas({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Kwerdas',
    debugShowCheckedModeBanner: false,
    routerConfig: router,
    theme: theme(ref.watch(dark)),
  );
}
