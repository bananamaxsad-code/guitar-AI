import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../core/music.dart';
import '../fretboard/geometry.dart';

class Hand {
  final List<Offset> joints;
  final String side;
  final double sideConfidence;
  const Hand(this.joints, this.side, this.sideConfidence);
  Iterable<Offset> get tips => [
    for (final k in [4, 8, 12, 16, 20]) joints[k],
  ];
  double angle(int a, int b, int c) {
    final u = joints[a] - joints[b], v = joints[c] - joints[b];
    return math.acos(
      ((u.dx * v.dx + u.dy * v.dy) / math.max(1e-9, u.distance * v.distance)).clamp(-1, 1),
    );
  }

  bool get usable =>
      joints.length == 21 &&
      joints.every((p) => p.isFinite) &&
      (joints[0] - joints[9]).distance > .045 &&
      (joints[5] - joints[17]).distance > .025;
  double motion(Hand prior) =>
      List.generate(21, (i) => (joints[i] - prior.joints[i]).distance).reduce((a, b) => a + b) / 21;
}

class Vision {
  final int ms;
  final List<Hand> hands;
  final double light;
  final Uint8List grid;
  final bool supported;
  Vision(this.ms, this.hands, this.light, this.grid, {this.supported = true});
  bool get lit => light >= 34 && light < 234;
}

class Sight {
  final int ms;
  final Position? position;
  final bool stable;
  const Sight(this.ms, this.position, this.stable);
}

/// Handedness is a classifier output, not a landmark confidence score.
/// Require one unambiguous tip and another frame at the same location.
class VisualEvidence {
  Vision? last;
  Sight? previous;
  Sight inspect(Vision v, Neck? neck, Target? target) {
    final old = last;
    last = v;
    Position? pos;
    bool stable = false;
    if (neck != null && v.lit && target != null && target.fret > 0) {
      final possible = <({Hand hand, Position pos})>[];
      for (final hand in v.hands.where((h) => h.usable)) {
        for (final tip in hand.tips.skip(1)) {
          final p = neck.locate(tip);
          if (p != null && p.index == target.index && p.confidence >= .63) {
            possible.add((hand: hand, pos: p));
          }
        }
      }
      if (possible.length == 1) {
        final hit = possible.single;
        pos = hit.pos;
        stable =
            old != null &&
            v.ms - old.ms < 210 &&
            old.hands.any((h) => h.usable && h.motion(hit.hand) < .027) &&
            previous?.position?.index == pos.index &&
            previous?.position?.fret == pos.fret;
      }
    }
    return previous = Sight(v.ms, pos, stable);
  }
}
