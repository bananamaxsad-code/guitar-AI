import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../design_system/ui.dart';
import '../../core/music.dart';
import '../audio_engine/capture.dart';
import '../fretboard/geometry.dart';
import '../hand_tracking/hands.dart';

class CameraView extends StatefulWidget {
  final CameraController camera;
  final ValueNotifier<Vision?> frames;
  final Target? target;
  final Chord? chord;
  final ValueChanged<Sight?> observation;
  final bool failed;
  const CameraView({
    super.key,
    required this.camera,
    required this.frames,
    required this.observation,
    required this.target,
    required this.chord,
    required this.failed,
  });
  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> {
  final marks = <Offset>[];
  final evidence = VisualEvidence();
  AnchorGuard? guard;
  bool marking = false;
  String? warning;
  Object? orientation;
  Vision? lastFrame;
  late final preview = RepaintBoundary(child: CameraPreview(widget.camera));
  @override
  void initState() {
    super.initState();
    widget.frames.addListener(onFrame);
    orientation = widget.camera.value.deviceOrientation;
  }

  @override
  void dispose() {
    widget.frames.removeListener(onFrame);
    super.dispose();
  }

  void clear() {
    guard = null;
    marks.clear();
    widget.observation(null);
  }

  void onFrame() {
    final v = widget.frames.value;
    final previous = lastFrame;
    lastFrame = v;
    var changed =
        v?.lit != previous?.lit ||
        v?.hands.isNotEmpty == true ||
        previous?.hands.isNotEmpty == true;
    if (v == null ||
        widget.camera.value.deviceOrientation != orientation ||
        guard?.aligned(v.grid) == false) {
      if (guard != null || marks.isNotEmpty) {
        changed = true;
        warning = 'moved';
        marking = false;
      }
      clear();
      orientation = widget.camera.value.deviceOrientation;
    }
    if (v != null) {
      widget.observation(evidence.inspect(v, guard?.neck, widget.target));
    }
    if (changed) setState(() {});
  }

  void mark(Offset pos, Size size) {
    final frame = widget.frames.value;
    if (frame == null || !frame.lit || nowMs - frame.ms > 400) return;
    setState(() {
      marks.add(Offset(pos.dx / size.width, pos.dy / size.height));
      if (marks.length < 4) return;
      final neck = Neck.tryBuild(marks);
      if (neck != null) guard = AnchorGuard(neck, frame.grid);
      if (guard == null || !guard!.aligned(frame.grid)) {
        clear();
        warning = 'badNeck';
      }
      marking = false;
    });
  }

  @override
  Widget build(BuildContext c) {
    final frame = widget.frames.value;
    final value = widget.camera.value;
    final landscape = MediaQuery.orientationOf(c) == Orientation.landscape;
    final aspect = landscape ? value.aspectRatio : 1 / value.aspectRatio;
    final message = widget.failed
        ? c.t('noModel')
        : frame == null
        ? c.t('loading')
        : !frame.lit
        ? c.t('noLight')
        : warning != null
        ? c.t(warning!)
        : marking
        ? c.t('mark${marks.length}')
        : frame.hands.isEmpty
        ? c.t('noHand')
        : '${c.t('hands')} · ${frame.hands.length}';
    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: aspect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: LayoutBuilder(
                  builder: (_, box) => GestureDetector(
                    onTapDown: marking ? (d) => mark(d.localPosition, box.biggest) : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        preview,
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: _Overlay(
                              frame?.hands ?? const [],
                              guard?.neck,
                              marks.toList(),
                              widget.chord,
                              widget.target,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            const Icon(Icons.videocam_rounded, color: mint, size: 19),
            const SizedBox(width: 6),
            Expanded(
              child: Text(message, style: style(13), maxLines: 3, overflow: TextOverflow.ellipsis),
            ),
            if (!widget.failed)
              TextButton(
                onPressed: frame == null
                    ? null
                    : () => setState(() {
                        final reset = guard != null || marking;
                        clear();
                        warning = null;
                        marking = !reset;
                      }),
                child: Text(
                  c.t(guard != null || marking ? 'reset' : 'calibrate'),
                  style: style(13),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Overlay extends CustomPainter {
  final List<Hand> hands;
  final Neck? neck;
  final List<Offset> marks;
  final Chord? chord;
  final Target? target;
  const _Overlay(this.hands, this.neck, this.marks, this.chord, this.target);
  @override
  void paint(Canvas canvas, Size s) {
    Offset screen(Offset p) => Offset(p.dx * s.width, p.dy * s.height);
    void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
      screen(a),
      screen(b),
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    void flag(Offset point, int label, Color color) {
      canvas.drawCircle(screen(point), 11, Paint()..color = ink);
      canvas.drawCircle(screen(point), 9.5, Paint()..color = color);
      final t = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '$label',
          style: style(12, color: ink),
        ),
      )..layout();
      t.paint(canvas, screen(point) - Offset(t.width / 2, t.height / 2));
    }

    for (final h in hands) {
      if (!h.usable) continue;
      final points = h.joints;
      for (final chain in [
        [0, 1, 2, 3, 4],
        [0, 5, 6, 7, 8],
        [5, 9, 10, 11, 12],
        [9, 13, 14, 15, 16],
        [13, 17, 18, 19, 20],
        [17, 0],
      ]) {
        for (int i = 1; i < chain.length; i++) {
          line(points[chain[i - 1]], points[chain[i]], const Color(0xbbbaaaff), 1.6);
        }
      }
      for (final p in points) {
        canvas.drawCircle(screen(p), 2.6, Paint()..color = paper);
      }
    }
    final board = neck;
    if (board == null) {
      for (int i = 0; i < marks.length; i++) {
        flag(marks[i], i + 1, amber);
      }
      return;
    }
    for (int i = 0; i <= 5; i++) {
      line(board.point(i, 0), board.point(i, 5), Colors.white70, i == 0 ? 3 : 1.2);
      line(
        board.point(0, i),
        board.point(5, i),
        i == target?.index ? mint : Colors.white54,
        i == target?.index ? 3 : 1,
      );
    }
    for (final t in chord?.targets ?? <Target>[]) {
      if (t.fret > 0 && t.fret <= 5) {
        flag(board.aim(t), t.finger, t.index == target?.index ? mint : const Color(0xffc7bdff));
      }
    }
  }

  @override
  bool shouldRepaint(_Overlay old) =>
      !listEquals(hands, old.hands) ||
      !identical(neck, old.neck) ||
      !listEquals(marks, old.marks) ||
      !identical(chord, old.chord) ||
      !identical(target, old.target);
}
