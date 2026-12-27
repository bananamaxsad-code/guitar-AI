import 'dart:async';
import 'dart:math' as math;

import 'package:permission_handler/permission_handler.dart';

import '../../design_system/ui.dart';
import '../../core/music.dart';
import '../audio_engine/analysis.dart';
import '../audio_engine/capture.dart';

class Tuner extends StatefulWidget {
  const Tuner({super.key});
  @override
  State<Tuner> createState() => _TunerState();
}

class _TunerState extends State<Tuner> with WidgetsBindingObserver {
  Microphone? mic;
  bool pending = false, denied = false;
  String key = tunings.keys.first;
  int? manual;
  Sound? sample;
  Timer? stale;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stale?.cancel();
    mic?.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      stop();
    }
  }

  void stop([bool fault = false]) {
    final old = mic;
    mic = null;
    old?.stop();
    stale?.cancel();
    if (mounted) {
      setState(() {
        denied = fault;
        pending = false;
        sample = null;
      });
    }
  }

  Future<void> start() async {
    if (mic != null) return;
    final m = Microphone();
    mic = m;
    setState(() {
      pending = true;
      denied = false;
    });
    try {
      await m.start(
        context.p.a4,
        (s) {
          if (!mounted || mic != m) return;
          setState(() => sample = s);
          stale?.cancel();
          stale = Timer(const Duration(milliseconds: 480), () {
            if (mounted) setState(() => sample = null);
          });
        },
        () {
          if (mic == m) stop(true);
        },
        poly: false,
      );
      if (mounted && mic == m) setState(() => pending = false);
    } catch (_) {
      if (mic == m) stop(true);
    }
  }

  @override
  Widget build(BuildContext c) {
    final a4 = c.p.a4, tuning = tunings[key]!;
    final pitch = sample?.pitch;
    final midi = pitch == null ? null : midiOf(pitch.hz, a4);
    final index = manual ?? (midi == null ? null : nearestString(tuning, midi));
    final ref = index == null ? null : frequency(tuning[index], a4);
    final delta = ref == null || pitch == null ? null : cents(pitch.hz, ref);
    final accurate = delta != null && delta.abs() <= 5;
    final direction = delta == null
        ? c.t(sample?.quality.name ?? 'tunerTip')
        : c.t(
            accurate
                ? 'inTune'
                : delta < 0
                ? 'up'
                : 'down',
          );
    return Frame(c.t('tuner'), [
      Sheet(
        pad: 16,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: key,
                      isExpanded: true,
                      items: [
                        for (final k in tunings.keys)
                          DropdownMenuItem(
                            value: k,
                            child: Text(
                              k == tunings.keys.first ? c.t('standard') : k,
                              style: style(16),
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        key = v!;
                        manual = null;
                      }),
                    ),
                  ),
                ),
                ChoiceChip(
                  label: Text(c.t('auto')),
                  selected: manual == null,
                  onSelected: (_) => setState(() => manual = null),
                ),
              ],
            ),
            gap,
            Semantics(
              liveRegion: true,
              child: Text(
                index == null ? '—' : nameOf(tuning[index]),
                style: style(64, color: accurate ? c.accent : c.fg, weight: FontWeight.w800),
              ),
            ),
            Text(
              pitch == null
                  ? (ref == null ? '—' : '${ref.toStringAsFixed(2)} ${c.t('hz')}')
                  : '${nameOf(midi!.round())}   ·   ${pitch.hz.toStringAsFixed(1)} ${c.t('hz')}',
              style: style(16, color: c.dim),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (delta ?? 0).clamp(-50, 50).toDouble()),
              duration: Duration(milliseconds: c.reduce ? 0 : 115),
              builder: (_, v, _) => CustomPaint(
                size: const Size(double.infinity, 105),
                painter: _Gauge(v, c.dim, c.accent, delta != null),
              ),
            ),
            Text(
              delta == null
                  ? '—'
                  : '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${c.t('cents')}',
              style: style(20, color: accurate ? c.accent : c.fg),
            ),
            small,
            Text(
              direction,
              textAlign: TextAlign.center,
              style: style(15, color: c.dim),
            ),
            gap,
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 8,
              children: [
                for (int i = 0; i < 6; i++)
                  Semantics(
                    label: '${c.t('string')} ${6 - i}',
                    selected: i == index,
                    child: Sheet(
                      pad: 0,
                      radius: 14,
                      color: index == i ? mint : c.layer,
                      tap: () => setState(() => manual = i),
                      child: SizedBox(
                        width: 48,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            children: [
                              Text('${6 - i}', style: style(12, color: index == i ? ink : c.dim)),
                              Text(
                                nameOf(tuning[i]),
                                style: style(16, color: index == i ? ink : c.fg),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      gap,
      if (denied) ...[
        Hint(c.t('denied')),
        TextButton(onPressed: openAppSettings, child: Text(c.t('settings'))),
      ],
      Primary(
        c.t(
          pending
              ? 'loading'
              : mic == null
              ? 'listen'
              : 'stop',
        ),
        pending
            ? null
            : mic == null
            ? start
            : stop,
        icon: mic == null ? Icons.mic_rounded : Icons.stop_rounded,
      ),
      gap,
      Row(
        children: [
          Expanded(child: Text(c.t('reference'), style: style(16))),
          Text('${a4.round()} ${c.t('hz')}', style: style(17, color: c.accent)),
        ],
      ),
      Slider(min: 420, max: 460, divisions: 40, value: a4, onChanged: (n) => c.p.set('a4', n)),
    ]);
  }
}

class _Gauge extends CustomPainter {
  final double cents;
  final Color dim, accent;
  final bool live;
  _Gauge(this.cents, this.dim, this.accent, this.live);
  @override
  void paint(Canvas canvas, Size s) {
    final center = Offset(s.width / 2, 205);
    Offset pt(double a, double r) => center + Offset(math.sin(a) * r, -math.cos(a) * r);
    final angle = math.min(.86, s.width / 457);
    for (int i = -25; i <= 25; i++) {
      final a = angle * i / 25;
      canvas.drawLine(
        pt(a, 185),
        pt(a, i % 5 == 0 ? 163 : 175),
        Paint()
          ..color = i.abs() < 3 ? accent : dim.withValues(alpha: .62)
          ..strokeWidth = i % 5 == 0 ? 2 : 1
          ..strokeCap = StrokeCap.round,
      );
    }
    if (live) {
      final a = cents * angle / 50;
      final paint = Paint()
        ..color = cents.abs() < 5 ? accent : amber
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(pt(a, 190), pt(a, 133), paint);
      canvas.drawCircle(pt(a, 190), 5, paint);
    }
  }

  @override
  bool shouldRepaint(_Gauge old) => true;
}
