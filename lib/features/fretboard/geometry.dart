import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../core/music.dart';

double fretDistance(num n, [double scale = 1]) => scale * (1 - math.pow(2, -n / 12));
Offset orient(Offset p, int degrees, bool mirror) {
  final q = switch (degrees % 360) {
    90 => Offset(1 - p.dy, p.dx),
    180 => Offset(1 - p.dx, 1 - p.dy),
    270 => Offset(p.dy, 1 - p.dx),
    _ => p,
  };
  return mirror ? Offset(1 - q.dx, q.dy) : q;
}

typedef Position = ({int index, int fret, double fraction, double confidence});

/// Four intersections, in perimeter order: 6/nut, 6/fret 5, 1/fret 5, 1/nut.
class Neck {
  final List<Offset> corners;
  final double a, b, c, d, e, f, g, h;
  Neck._(this.corners, this.a, this.b, this.c, this.d, this.e, this.f, this.g, this.h);
  static Neck? tryBuild(List<Offset> p) {
    if (p.length != 4 ||
        p.any((v) => !v.isFinite || v.dx < 0 || v.dy < 0 || v.dx > 1 || v.dy > 1)) {
      return null;
    }
    final edges = [for (int i = 0; i < 4; i++) p[(i + 1) % 4] - p[i]];
    double cross(Offset a, Offset b) => a.dx * b.dy - b.dx * a.dy;
    final signs = [for (int i = 0; i < 4; i++) cross(edges[i], edges[(i + 1) % 4])];
    if (!signs.every((s) => s > .009) && !signs.every((s) => s < -.009)) return null;
    for (int i = 0; i < 4; i++) {
      final length = edges[i].distance;
      if (length < (i.isEven ? .21 : .045) || length > edges[(i + 2) % 4].distance * 2.7) {
        return null;
      }
    }
    final u = p[1] - p[2], v = p[3] - p[2], w = p[0] - p[1] + p[2] - p[3];
    final det = cross(u, v);
    final g = cross(w, v) / det, h = cross(u, w) / det;
    if (1 + g < .3 || 1 + h < .3 || 1 + g + h < .3) return null;
    final s = p[1] * (1 + g) - p[0], t = p[3] * (1 + h) - p[0];
    return Neck._(List.unmodifiable(p), s.dx, t.dx, p[0].dx, s.dy, t.dy, p[0].dy, g, h);
  }

  Offset point(num fret, num index) {
    final x = fretDistance(fret) / fretDistance(5), y = index / 5;
    final w = g * x + h * y + 1;
    return Offset((a * x + b * y + c) / w, (d * x + e * y + f) / w);
  }

  Offset aim(Target t) => point(t.fret == 0 ? 0 : t.fret - .28, t.index);
  Position? locate(Offset p) {
    final aa = a - p.dx * g, bb = b - p.dx * h, dd = d - p.dy * g, ee = e - p.dy * h;
    final det = aa * ee - bb * dd;
    if (det.abs() < 1e-8) return null;
    final u = ((p.dx - c) * ee - bb * (p.dy - f)) / det;
    final line = (aa * (p.dy - f) - (p.dx - c) * dd) / det * 5;
    if (u < 0 || u > 1 || line < -.44 || line > 5.44) return null;
    final fret = -12 * math.log(1 - u * fretDistance(5)) / math.ln2;
    final frac = fret - fret.floor();
    final quality =
        (1 - 2 * (line - line.round()).abs()) * (math.min(frac, 1 - frac) * 5).clamp(0, 1);
    return (
      index: line.round(),
      fret: fret.ceil(),
      fraction: frac,
      confidence: quality.clamp(0, 1),
    );
  }
}

abstract interface class FretboardTracker {
  bool aligned(Uint8List current);
}

/// Compare textured areas around the four anchors. Invalidate instead of
/// silently attaching targets to a moving instrument or a blank background.
class AnchorGuard implements FretboardTracker {
  final Neck neck;
  final Uint8List baseline;
  static const side = 64;
  AnchorGuard(this.neck, this.baseline);
  @override
  bool aligned(Uint8List current) {
    if (current.length != side * side || baseline.length != current.length) return false;
    int good = 0;
    for (final anchor in neck.corners) {
      final x = (anchor.dx * 63).round().clamp(3, 60), y = (anchor.dy * 63).round().clamp(3, 60);
      double delta = 0, avg = 0, power = 0;
      for (int j = -3; j <= 3; j++) {
        for (int i = -3; i <= 3; i++) {
          final k = (y + j) * side + x + i;
          avg += baseline[k];
          power += baseline[k] * baseline[k];
          delta += (baseline[k] - current[k]).abs();
        }
      }
      if (power / 49 - math.pow(avg / 49, 2) > 24 && delta / 49 < 25) good++;
    }
    return good >= 3;
  }
}
