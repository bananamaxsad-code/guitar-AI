import '../../design_system/ui.dart';
import '../../core/music.dart';

class Diagram extends StatelessWidget {
  final Chord chord;
  final int? highlight;
  final double width;
  const Diagram(this.chord, {super.key, this.width = 160, this.highlight});
  @override
  Widget build(BuildContext c) {
    final labels = [
      for (int i = 0; i < 6; i++) '${6 - i} ${chord.fret(i) < 0 ? c.t('muted') : chord.fret(i)}',
    ];
    return Semantics(
      label: '${chord.name}, ${labels.join(', ')}',
      child: AnimatedSwitcher(
        duration: c.motion,
        child: SizedBox(
          key: ValueKey(chord.id),
          width: width,
          height: width * 1.1,
          child: CustomPaint(
            painter: _Chart(
              chord,
              c.p.left,
              c.fg,
              c.dim,
              c.accent,
              c.light ? Colors.white : ink,
              highlight,
            ),
          ),
        ),
      ),
    );
  }
}

class _Chart extends CustomPainter {
  final Chord shape;
  final bool left;
  final Color fg, dim, accent, inside;
  final int? focus;
  _Chart(this.shape, this.left, this.fg, this.dim, this.accent, this.inside, this.focus);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 180, size.height / 198);
    final brush = Paint()..strokeCap = StrokeCap.round;
    double x(int index) => 15 + (left ? 5 - index : index) * 30.0;
    void line(Offset a, Offset b, double width, Color color) => canvas.drawLine(
      a,
      b,
      brush
        ..color = color
        ..strokeWidth = width,
    );
    void digit(String label, double x, double y, Color color, double scale) {
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: label,
          style: style(scale, color: color, weight: FontWeight.w800),
        ),
      )..layout();
      text.paint(canvas, Offset(x - text.width / 2, y - text.height / 2));
    }

    for (int f = 0; f <= 5; f++) {
      final y = 31 + f * 30.0;
      line(
        Offset(15, y),
        Offset(165, y),
        f == 0 ? 5 : 1.7,
        f == 0 ? fg : dim.withValues(alpha: .62),
      );
    }
    for (int i = 0; i < 6; i++) {
      final fret = shape.fret(i);
      line(
        Offset(x(i), 31),
        Offset(x(i), 181),
        focus == i ? 4 : 2.2 - i * .19,
        focus == i ? accent : dim.withValues(alpha: .8),
      );
      if (fret < 0) {
        line(Offset(x(i) - 4.5, 8), Offset(x(i) + 4.5, 17), 2.6, dim);
        line(Offset(x(i) - 4.5, 17), Offset(x(i) + 4.5, 8), 2.6, dim);
      } else if (fret == 0) {
        canvas.drawCircle(
          Offset(x(i), 12.5),
          6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = focus == i ? accent : fg,
        );
      } else {
        final y = 16 + fret * 30.0;
        canvas.drawCircle(Offset(x(i), y), 12.6, brush..color = accent);
        digit(shape.finger(i).toString(), x(i), y, inside, 16);
      }
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.shape != shape || old.left != left || old.fg != fg || old.focus != focus;
}

class ShapeInfo extends StatelessWidget {
  final Chord chord;
  const ShapeInfo(this.chord, {super.key});
  @override
  Widget build(BuildContext c) => Sheet(
    child: Column(
      children: [
        Text(chord.name, style: style(30)),
        small,
        Text(chord.notes, style: style(16, color: c.accent)),
        gap,
        Diagram(chord, width: 192),
        Hint(c.t('fretLegend')),
        gap,
        for (final t in chord.targets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Text('${c.t('string')} ${t.string}', style: style(14)),
                space,
                Expanded(
                  child: Text(
                    t.fret == 0
                        ? c.t('open')
                        : '${c.t('fret')} ${t.fret}  ·  ${c.t('finger')} ${t.finger}',
                    style: style(14, color: c.dim),
                  ),
                ),
                Text(nameOf(t.midi), style: style(15, color: c.accent)),
              ],
            ),
          ),
        small,
        Hint(c.t(chord.barre ? 'barre' : 'simple')),
      ],
    ),
  );
}
