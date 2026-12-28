import 'dart:async';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../design_system/ui.dart';
import '../../core/music.dart';
import '../ai_coach/voice.dart';
import '../ai_coach/commands.dart';
import '../audio_engine/capture.dart';
import '../audio_engine/analysis.dart';
import '../camera/service.dart';
import '../camera/overlay.dart';
import '../chord_library/diagram.dart';
import '../hand_tracking/hands.dart';
import '../learning/course.dart';
import '../rhythm_detection/rhythm.dart';
import '../sensor_fusion/evaluate.dart';

enum Stage { setup, starting, ready, playing, paused, denied, ending }

class LivePage extends StatefulWidget {
  final Lesson lesson;
  const LivePage(this.lesson, {super.key});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with WidgetsBindingObserver {
  final frames = ValueNotifier<Vision?>(null);
  final coach = LocalCoach();
  final stopwatch = Stopwatch();
  late final SessionEngine engine;
  late int bpm;
  late bool useCamera;
  bool speechAvailable = false, listening = false;
  bool initialized = false, videoFailed = false, modelFailed = false;
  Stage stage = Stage.setup;
  int epoch = 0, tick = -1, seconds = 0;
  Microphone? mic;
  LocalCamera? camera;
  Future<void> shutdown = Future.value();
  Sound? sample;
  Sight? sight;
  BeatGrid? grid;
  Timer? pulse;
  String? feedback;
  int feedbackAt = -10000;
  Lesson get lesson => widget.lesson;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SpeechInput.available().then((ok) {
      if (mounted) setState(() => speechAvailable = ok);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    engine = SessionEngine(lesson, context.p.a4);
    bpm = context.p.tempo(lesson);
    useCamera = context.p.camera;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached ||
        (state == AppLifecycleState.inactive && stage == Stage.playing)) {
      if ([Stage.starting, Stage.playing, Stage.ready].contains(stage)) pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    halt();
    SpeechInput.cancel();
    frames.dispose();
    super.dispose();
  }

  Future<void> halt() {
    epoch++;
    pulse?.cancel();
    pulse = null;
    stopwatch.stop();
    final m = mic, v = camera;
    mic = null;
    camera = null;
    sample = null;
    sight = null;
    return shutdown = Future.wait([
      shutdown,
      coach.stop(),
      if (m != null) m.stop(),
      if (v != null) v.stop(),
    ]).then<void>((_) {}).catchError((Object _) {});
  }

  void pause() {
    halt();
    setState(() {
      stage = Stage.paused;
      feedback = null;
    });
  }

  Future<void> prepare({bool resume = false}) async {
    final version = ++epoch;
    final prefs = context.p;
    setState(() {
      stage = Stage.starting;
      videoFailed = false;
      modelFailed = false;
    });
    await shutdown;
    if (!mounted || epoch != version) return;
    frames.value = null;
    void denied() {
      if (mounted && epoch == version) {
        halt();
        setState(() => stage = Stage.denied);
      }
    }

    try {
      final m = mic = Microphone();
      await m.start(prefs.a4, observe, denied, poly: lesson.kind == Exercise.free);
    } catch (_) {
      denied();
      return;
    }
    if (!mounted || epoch != version) return;
    if (useCamera) {
      final v = camera = LocalCamera();
      try {
        await v.start(
          prefs.front,
          (view) {
            if (mounted && epoch == version) frames.value = view;
          },
          () {
            if (mounted && epoch == version) setState(() => modelFailed = true);
          },
        );
      } catch (_) {
        videoFailed = true;
        await v.stop();
        if (camera == v) camera = null;
      }
    }
    if (!mounted || epoch != version) return;
    setState(() => stage = Stage.ready);
    pulse = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted || epoch != version) return;
      final now = nowMs;
      if (frames.value != null && now - frames.value!.ms > 500) frames.value = null;
      final nextBeat = grid?.beat(now) ?? -1;
      if (tick != nextBeat ||
          seconds != stopwatch.elapsed.inSeconds ||
          sample != null && now - sample!.ms > 500) {
        setState(() {
          tick = nextBeat;
          seconds = stopwatch.elapsed.inSeconds;
          if (sample != null && now - sample!.ms > 500) sample = null;
        });
      }
    });
    if (resume) begin();
  }

  String cue(BuildContext c) {
    final t = engine.current?.target;
    if (t == null) return c.t('freeSub');
    return '${c.t('string')} ${t.string} · ${t.fret == 0 ? c.t('open') : '${c.t('fret')} ${t.fret}, ${c.t('finger')} ${t.finger}'}';
  }

  void speak(String text, {bool force = false}) {
    final m = mic;
    if (m != null && context.p.voice) coach.say(text, context.p.english, m, force: force);
  }

  Future<void> voiceCommand() async {
    if (listening) return;
    final wasPlaying = stage == Stage.playing;
    final prepared = stage == Stage.ready;
    final previous = feedback;
    if (wasPlaying || prepared) {
      pause();
      await shutdown;
    }
    if (!mounted) return;
    setState(() => listening = true);
    context.message(context.t('commandHelp'));
    final words = await SpeechInput.listen(context.p.english);
    if (!mounted) return;
    setState(() => listening = false);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final command = commandOf(words ?? '');
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    if (command == null) {
      context.message(context.t(words == null ? 'offlineSpeech' : 'unrecognized'));
      return;
    }
    if (command == Command.pause) return;
    if (command == Command.slower) tempo(-10);
    final prompt = command == Command.repeat
        ? cue(context)
        : command == Command.explain
        ? (previous ?? context.t('noNotes'))
        : null;
    await prepare(resume: wasPlaying || command == Command.start || command == Command.resume);
    if (mounted && prompt != null && mic != null) {
      setState(() {
        feedback = prompt;
        feedbackAt = nowMs;
      });
      speak(prompt, force: true);
    }
  }

  void begin() {
    stopwatch.start();
    setState(() {
      grid = BeatGrid(nowMs, bpm, context.p.latency);
      stage = Stage.playing;
      feedback = null;
      engine.lastAttack = sample?.attackMs ?? -1;
    });
    if (lesson.kind != Exercise.rhythm && lesson.kind != Exercise.free) {
      speak(cue(context), force: true);
    }
  }

  void observe(Sound s) {
    if (!mounted || mic == null) return;
    if (stage != Stage.playing) {
      sample = s;
      if (stage == Stage.ready) setState(() {});
      return;
    }
    final event = engine.assess(s, sight, grid);
    if (event != null) {
      final v = event.verdict;
      feedbackAt = s.ms;
      feedback = context.t(
        v == Verdict.otherNote && engine.missed.length.isEven ? 'again' : v.name,
      );
      if (event.observedFret != null) feedback = '$feedback ${event.observedFret}';
      if (event.error != null) feedback = '$feedback · ${event.error} ${context.t('ms')}';
      if (v == Verdict.correct || v == Verdict.confirmed) {
        HapticFeedback.selectionClick();
        if (engine.complete) {
          HapticFeedback.mediumImpact();
          finish();
          return;
        }
      } else if (engine.missed.length.isEven && lesson.kind != Exercise.rhythm) {
        speak(feedback!);
      }
    }
    if (mounted) setState(() => sample = s);
  }

  Future<void> finish() async {
    if (stage == Stage.ending) return;
    final p = context.p;
    setState(() => stage = Stage.ending);
    await halt();
    final session = Session.finish(engine, stopwatch.elapsed.inSeconds, bpm);
    await p.record(session);
    if (mounted) context.replace('/result/${session.id}');
  }

  void tempo(int amount) {
    setState(() {
      bpm = (bpm + amount).clamp(35, 180);
      grid = BeatGrid(nowMs, bpm, context.p.latency);
    });
  }

  @override
  Widget build(BuildContext c) {
    final p = c.p;
    final started = stage == Stage.ready || stage == Stage.playing;
    final landscape = MediaQuery.orientationOf(c) == Orientation.landscape;
    final video = camera?.controller;
    final preview = started && video != null && video.value.isInitialized
        ? CameraView(
            key: ObjectKey(video),
            camera: video,
            frames: frames,
            observation: (s) => sight = s,
            target: engine.current?.target,
            chord: engine.current?.chord,
            failed: modelFailed,
          )
        : null;
    return PopScope(
      canPop: stage != Stage.playing && stage != Stage.ending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && stage == Stage.playing) pause();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            started
                ? '${duration(stopwatch.elapsed.inSeconds)}  ·  ${c.titleOf(lesson)}'
                : c.titleOf(lesson),
            style: style(18),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (speechAvailable && stage != Stage.starting && stage != Stage.ending)
              IconButton(
                onPressed: listening ? null : voiceCommand,
                tooltip: c.t('commands'),
                icon: Icon(listening ? Icons.hearing_rounded : Icons.record_voice_over_outlined),
              ),
            if (started) Icon(Icons.mic_rounded, color: c.accent, size: 21),
            IconButton(
              onPressed: () {
                if (p.voice) coach.stop();
                p.set('voice', !p.voice);
              },
              icon: Icon(p.voice ? Icons.volume_up_rounded : Icons.volume_off_outlined),
              tooltip: c.t('voice'),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: started
                ? Column(
                    children: [
                      Expanded(
                        child: landscape && preview != null
                            ? Row(
                                children: [
                                  Expanded(flex: 6, child: preview),
                                  space,
                                  Expanded(flex: 5, child: panel(c)),
                                ],
                              )
                            : Column(
                                children: [
                                  if (preview != null) Expanded(flex: 5, child: preview),
                                  Expanded(flex: 6, child: panel(c)),
                                ],
                              ),
                      ),
                      small,
                      controls(c),
                    ],
                  )
                : intro(c),
          ),
        ),
      ),
    );
  }

  Widget intro(BuildContext c) {
    if (listening) return Center(child: Text(c.t('listening'), style: style(21)));
    if (stage == Stage.starting || stage == Stage.ending) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [const CircularProgressIndicator(), gap, Hint(c.t('loading'))],
        ),
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          children: [
            if (stage == Stage.denied) ...[
              gap,
              Icon(Icons.mic_off_outlined, color: c.dim, size: 55),
              gap,
              Hint(c.t('denied')),
              TextButton(onPressed: openAppSettings, child: Text(c.t('settings'))),
            ] else ...[
              if (stage == Stage.paused) ...[Text(c.t('pause'), style: style(25)), gap],
              if (engine.current?.chord != null)
                Center(child: Diagram(engine.current!.chord!, width: 142))
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset('assets/images/frets.png', height: 155, fit: BoxFit.cover),
                ),
              gap,
              Text(c.t('prep'), style: style(16)),
              small,
              Hint(c.t('headphones')),
              small,
              Hint(c.t(lesson.kind == Exercise.free ? 'explain' : 'checkSub')),
            ],
            gap,
            Sheet(
              pad: 4,
              child: SwitchListTile(
                title: Text(c.t(useCamera ? 'videoOn' : 'audioOnly')),
                secondary: Icon(useCamera ? Icons.videocam_outlined : Icons.mic),
                value: useCamera,
                onChanged: (v) => setState(() => useCamera = v),
              ),
            ),
            gap,
            Primary(
              c.t(
                stage == Stage.paused
                    ? 'resume'
                    : stage == Stage.denied
                    ? 'retry'
                    : 'listen',
              ),
              () => prepare(resume: stage == Stage.paused),
              icon: Icons.mic_rounded,
            ),
            if (stage == Stage.paused) ...[
              small,
              TextButton(onPressed: finish, child: Text(c.t('finish'))),
            ],
            if (speechAvailable) ...[small, Hint(c.t('commandHelp'))],
            small,
            Hint(c.t('privacyTip')),
          ],
        ),
      ),
    );
  }

  Widget controls(BuildContext c) {
    if (stage == Stage.ready) {
      return SizedBox(width: double.infinity, child: Primary(c.t('start'), begin));
    }
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => speak(feedback ?? cue(c), force: true),
          tooltip: c.t('repeat'),
          icon: const Icon(Icons.replay_rounded),
        ),
        space,
        Expanded(child: Primary(c.t('pause'), pause, icon: Icons.pause_rounded)),
        space,
        TextButton(onPressed: finish, child: Text(c.t('finish'))),
      ],
    );
  }

  Widget panel(BuildContext c) {
    final step = engine.current;
    final pitch = sample?.pitch;
    final note = pitch == null ? '—' : nameOf(midiOf(pitch.hz, c.p.a4).round());
    final quality = sample?.quality;
    final warning = [Quality.clipped, Quality.noisy, Quality.measuring].contains(quality);
    final info = warning
        ? c.t(quality!.name)
        : feedback != null && nowMs - feedbackAt < 3600
        ? feedback!
        : step == null
        ? c.t(quality == null || quality == Quality.clear ? 'freeSub' : quality.name)
        : c.t('waiting');
    if (stage == Stage.ready) {
      return ListView(
        children: [
          if (videoFailed) ...[Hint(c.t('cameraOff')), small],
          Tile(
            Icons.mic_none_rounded,
            c.t('soundReady'),
            sub: warning ? c.t(quality!.name) : c.t('tunerTip'),
            end: Text(note, style: style(24, color: c.accent)),
          ),
          gap,
          Text(cue(c), style: style(19)),
          small,
          Hint(c.t('prep')),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        if (step != null) ...[Meter(engine.success / engine.steps.length), small],
        Sheet(
          pad: 15,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (step != null)
                          Text(
                            '${engine.success + 1} / ${engine.steps.length}   ·   ${c.t('mic')}  $note',
                            style: style(13, color: c.dim),
                          ),
                        Text(
                          step == null
                              ? note
                              : '${step.chord == null ? '' : '${step.chord!.name}  ·  '}${nameOf(step.target.midi)}',
                          style: style(34, color: c.accent),
                        ),
                        if (step != null) Text(cue(c), style: style(16)),
                        if (sample?.chord != null)
                          Text('${c.t('likely')} ${sample!.chord!.name}', style: style(18)),
                        if (pitch != null)
                          Hint(
                            '${pitch.hz.toStringAsFixed(1)} ${c.t('hz')}  ·  ${percent(pitch.confidence)}',
                          ),
                      ],
                    ),
                  ),
                  if (step?.chord != null)
                    Diagram(step!.chord!, width: 94, highlight: step.target.index),
                ],
              ),
              small,
              Semantics(
                liveRegion: true,
                child: AnimatedSwitcher(
                  duration: c.motion,
                  child: Text(
                    info,
                    key: ValueKey(info),
                    style: style(15, color: warning ? amber : c.fg),
                  ),
                ),
              ),
              if (step != null && step.target.fret > 0 && sight?.stable != true) ...[
                small,
                Hint(c.t('unknown')),
              ],
            ],
          ),
        ),
        Row(
          children: [
            IconButton(
              onPressed: () => tempo(-5),
              icon: const Icon(Icons.remove),
              tooltip: '−5 BPM',
            ),
            Text('$bpm BPM', style: style(14)),
            IconButton(onPressed: () => tempo(5), icon: const Icon(Icons.add), tooltip: '+5 BPM'),
            const Spacer(),
            for (int i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(left: 7),
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: tick % 4 == i ? mint : c.layer,
                  child: Text('${i + 1}', style: style(12, color: tick % 4 == i ? ink : c.dim)),
                ),
              ),
          ],
        ),
        if (lesson.kind == Exercise.free) Hint(c.t('explain')),
        if (videoFailed) Hint(c.t('cameraOff')),
      ],
    );
  }
}
