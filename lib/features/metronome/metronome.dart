import 'dart:async';

import '../../design_system/ui.dart';
import '../audio_engine/capture.dart';
import '../rhythm_detection/rhythm.dart';
import 'sound.dart';

class Metronome extends StatefulWidget {
  const Metronome({super.key});
  @override
  State<Metronome> createState() => _MetronomeState();
}

class _MetronomeState extends State<Metronome> with WidgetsBindingObserver {
  int bpm = 80, beats = 4, current = -1;
  bool playing = false;
  final taps = <int>[];
  Playback? playback;
  Timer? clockTick, debounce;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && playing) stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    clockTick?.cancel();
    playback?.dispose();
    super.dispose();
  }

  void stop() {
    debounce?.cancel();
    clockTick?.cancel();
    playback?.stop();
    setState(() {
      playing = false;
      current = -1;
    });
  }

  Future<void> play() async {
    setState(() => playing = true);
    try {
      final grid = await (playback ??= Playback()).play(bpm: bpm, beats: beats);
      if (mounted && playing && grid != null) animate(grid);
    } catch (_) {
      if (mounted) {
        stop();
        context.message(context.t('error'));
      }
    }
  }

  void animate(BeatGrid grid) {
    clockTick?.cancel();
    clockTick = Timer.periodic(const Duration(milliseconds: 26), (_) {
      final i = grid.beat(nowMs) % beats;
      if (current != i) setState(() => current = i);
    });
  }

  void change(int v, [int? n]) {
    setState(() {
      bpm = v.clamp(30, 240);
      beats = n ?? beats;
    });
    if (playing) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 180), play);
    }
  }

  void tap() {
    final t = nowMs;
    if (taps.isNotEmpty && t - taps.last > 2200) taps.clear();
    taps.add(t);
    if (taps.length > 6) taps.removeAt(0);
    if (taps.length > 1 && taps.last != taps.first) {
      change((60000 * (taps.length - 1) / (taps.last - taps.first)).round());
    }
  }

  @override
  Widget build(BuildContext c) => Frame(c.t('metronome'), [
    Sheet(
      child: Column(
        children: [
          gap,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (int i = 0; i < beats; i++)
                AnimatedContainer(
                  duration: Duration(milliseconds: c.reduce ? 0 : 70),
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: current == i ? mint : c.layer,
                    border: i == 0 ? Border.all(color: c.accent) : null,
                  ),
                  child: Text('${i + 1}', style: style(13, color: current == i ? ink : c.dim)),
                ),
            ],
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: () => change(bpm - 1),
                icon: const Icon(Icons.remove_rounded),
                tooltip: '−1 BPM',
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$bpm', style: style(82, weight: FontWeight.w800)),
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => change(bpm + 1),
                icon: const Icon(Icons.add_rounded),
                tooltip: '+1 BPM',
              ),
            ],
          ),
          Hint('BPM'),
          gap,
          Slider(
            min: 30,
            max: 240,
            divisions: 210,
            value: bpm.toDouble(),
            onChanged: (v) => change(v.round()),
          ),
          gap,
          Primary(
            c.t(playing ? 'stop' : 'start'),
            playing ? stop : play,
            icon: playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
          ),
          small,
          TextButton.icon(
            onPressed: tap,
            icon: const Icon(Icons.touch_app_rounded),
            label: Text(c.t('tapTempo')),
          ),
        ],
      ),
    ),
    Section(c.t('beats')),
    Wrap(
      spacing: 8,
      children: [
        for (final n in [2, 3, 4, 5, 6, 7])
          ChoiceChip(
            label: Text('$n'),
            showCheckmark: false,
            selected: beats == n,
            onSelected: (_) => change(bpm, n),
          ),
      ],
    ),
  ]);
}
