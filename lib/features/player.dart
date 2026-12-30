import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import '../data/book.dart';
import '../data/chords.dart';
import '../widgets/design.dart';
import 'chord_library.dart';

class Player extends ConsumerStatefulWidget {
  final String id;
  const Player(this.id, {super.key});
  @override
  ConsumerState<Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<Player> with WidgetsBindingObserver {
  final scroll = ScrollController();
  int steps = 0;
  double speed = 25;
  Timer? timer;
  AudioPlayer? audio;
  bool ticking = false;
  int bpm = 80;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stop();
  }

  void stop() {
    timer?.cancel();
    timer = null;
    audio?.pause();
    if (mounted) setState(() => ticking = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    audio?.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> metronome() async {
    if (ticking) {
      setState(() => ticking = false);
      await audio?.pause();
      return;
    }
    setState(() => ticking = true);
    try {
      if (audio == null) {
        audio = AudioPlayer();
        await audio!.setAsset('assets/beat.wav');
        await audio!.setLoopMode(LoopMode.one);
      }
      if (!mounted || !ticking) return;
      await audio!.setSpeed(bpm / 80);
      if (mounted && ticking) await audio!.play();
    } catch (_) {
      if (mounted) {
        audio?.dispose();
        audio = null;
        setState(() => ticking = false);
        inform(context, 'Unable to start the metronome.');
      }
    }
  }

  void autoScroll() {
    if (timer != null) {
      timer!.cancel();
      setState(() => timer = null);
      return;
    }
    if (!scroll.hasClients || scroll.position.maxScrollExtent == 0) {
      inform(context, 'The full chart is already on screen.');
      return;
    }
    if (scroll.position.extentAfter < 1) scroll.jumpTo(0);
    setState(
      () => timer = Timer.periodic(const Duration(milliseconds: 32), (t) {
        if (!scroll.hasClients || scroll.position.extentAfter < 1) {
          t.cancel();
          if (mounted) setState(() => timer = null);
          return;
        }
        scroll.jumpTo(
          (scroll.offset + speed * .032).clamp(
            0.0,
            scroll.position.maxScrollExtent,
          ),
        );
      }),
    );
  }

  void edit() {
    stop();
    context.push('/edit?id=${Uri.encodeComponent(widget.id)}');
  }

  Future<void> remove(Song s) async {
    stop();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.custom ? 'Delete personal song?' : 'Remove your chart?'),
        content: Text(s.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      final book = ref.read(library.notifier);
      if (s.custom) {
        await book.delete(s);
        if (mounted) context.pop();
      } else {
        await book.save(s.update(chart: ''));
      }
    } catch (_) {
      if (mounted) inform(context, 'Unable to remove chart.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final song = ref.watch(library)[widget.id];
    if (song == null) return const Scaffold();
    final has = song.chart.isNotEmpty;
    final rows = has ? parseChart(song.chart) : <List<String>>[];
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(song.group),
        actions: [
          if (has && !song.exercise) ...[
            IconButton(
              tooltip: 'Edit',
              onPressed: edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Remove',
              onPressed: () => remove(song),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
          Heart(song),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (!has) ...[
                      Center(child: Cover(song.cover, size: 210)),
                      const SizedBox(height: 24),
                      Center(child: heading(song.title, size: 32)),
                      Text(
                        song.artist,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 30),
                      const Icon(Icons.note_add_outlined, size: 42),
                      const SizedBox(height: 10),
                      const Text(
                        'Add your chords',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'This catalog entry has no chart yet. Type your chords or import a text file to practice offline.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: edit,
                        icon: const Icon(Icons.add),
                        label: const Text('Add or import chart'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/song?id=drill:1'),
                        child: const Text('Try a beginner exercise'),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Cover(song.cover, size: 66),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                heading(song.title),
                                Text(song.artist),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Transpose'),
                          IconButton(
                            tooltip: 'Down a semitone',
                            onPressed: steps <= -11
                                ? null
                                : () => setState(() => steps--),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          TextButton(
                            onPressed: () => setState(() => steps = 0),
                            child: Text(steps > 0 ? '+$steps' : '$steps'),
                          ),
                          IconButton(
                            tooltip: 'Up a semitone',
                            onPressed: steps >= 11
                                ? null
                                : () => setState(() => steps++),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Tap any chord for finger placement.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      for (final row in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              for (int i = 0; i < 4; i++)
                                Expanded(
                                  child: i >= row.length
                                      ? const SizedBox()
                                      : Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: Builder(
                                            builder: (c) {
                                              final chord = transpose(
                                                row[i],
                                                steps,
                                              )!;
                                              return FilledButton.tonal(
                                                style: FilledButton.styleFrom(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 3,
                                                      ),
                                                  backgroundColor:
                                                      colors.primaryContainer,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                ),
                                                onPressed: () {
                                                  if (timer != null) {
                                                    autoScroll();
                                                  }
                                                  showModalBottomSheet(
                                                    context: context,
                                                    showDragHandle: true,
                                                    builder: (_) => SafeArea(
                                                      child:
                                                          SingleChildScrollView(
                                                            child: SizedBox(
                                                              width: double
                                                                  .infinity,
                                                              child: Diagram(
                                                                chord,
                                                              ),
                                                            ),
                                                          ),
                                                    ),
                                                  );
                                                },
                                                child: FittedBox(
                                                  child: Text(
                                                    chord,
                                                    style: const TextStyle(
                                                      fontSize: 21,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (has)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton.filledTonal(
                              tooltip: timer == null
                                  ? 'Auto-scroll'
                                  : 'Pause scrolling',
                              onPressed: autoScroll,
                              icon: Icon(
                                timer == null
                                    ? Icons.keyboard_double_arrow_down
                                    : Icons.pause,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text('Scroll'),
                            Expanded(
                              child: Slider(
                                min: 5,
                                max: 80,
                                value: speed,
                                onChanged: (v) => setState(() => speed = v),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            IconButton.filled(
                              tooltip: ticking ? 'Stop beat' : 'Start beat',
                              onPressed: metronome,
                              icon: Icon(
                                ticking ? Icons.stop : Icons.play_arrow,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text('$bpm BPM'),
                            Expanded(
                              child: Slider(
                                min: 40,
                                max: 160,
                                divisions: 120,
                                value: bpm.toDouble(),
                                onChanged: (v) {
                                  setState(() => bpm = v.round());
                                },
                                onChangeEnd: (_) => audio?.setSpeed(bpm / 80),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
