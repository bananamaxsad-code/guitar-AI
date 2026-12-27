import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/progress/progress.dart';

export 'package:material_ui/material_ui.dart' hide Feedback;
export 'package:go_router/go_router.dart';

export '../features/progress/progress.dart';
export '../l10n/strings.dart';

const mint = Color(0xff32E6A1),
    violet = Color(0xff8B7CFF),
    ink = Color(0xff0B0D10),
    slate = Color(0xff15181D),
    raised = Color(0xff1D2128),
    paper = Color(0xffF7F8FA),
    muted = Color(0xff9CA3AF),
    amber = Color(0xffF5B942),
    pink = Color(0xffFF6577);

class Scope extends InheritedNotifier<Progress> {
  const Scope({super.key, required super.notifier, required super.child});
}

extension Skin on BuildContext {
  Progress get p => dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  bool get light => Theme.of(this).brightness == Brightness.light;
  Color get panel => light ? Colors.white : slate;
  Color get layer => light ? const Color(0xffe6eceb) : raised;
  Color get fg => light ? ink : paper;
  Color get dim => light ? const Color(0xff535D67) : muted;
  Color get accent => light ? const Color(0xff006A46) : mint;
  Color get purple => light ? const Color(0xff5943bf) : const Color(0xffab9fff);
  bool get reduce => MediaQuery.disableAnimationsOf(this);
  Duration get motion => Duration(milliseconds: reduce ? 0 : 260);
  void message(String text) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void open(String dest) => push('/$dest');
}

TextStyle style(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w700,
  double? spacing,
}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  height: 1.26,
  color: color,
  letterSpacing: spacing ?? (size >= 22 ? -.65 : 0),
);
ThemeData theme(bool light) {
  final primary = light ? const Color(0xff006A46) : mint;
  final bg = light ? const Color(0xffF2F5F5) : ink;
  final surface = light ? Colors.white : slate;
  final fg = light ? ink : paper;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: light ? Brightness.light : Brightness.dark,
      ).copyWith(
        primary: primary,
        onPrimary: light ? Colors.white : ink,
        surface: surface,
        onSurface: fg,
        secondary: violet,
        error: light ? const Color(0xffB4002B) : pink,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarThemeData(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: style(21, color: fg),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: mint,
        foregroundColor: ink,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 14),
        textStyle: style(15, weight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size.square(48)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: primary.withValues(alpha: .13),
      side: BorderSide(color: fg.withValues(alpha: .10)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerColor: fg.withValues(alpha: .08),
  );
}

const gap = SizedBox(height: 16), small = SizedBox(height: 8), space = SizedBox(width: 12);

class Sheet extends StatelessWidget {
  final Widget child;
  final VoidCallback? tap;
  final Color? color;
  final double pad, radius;
  const Sheet({
    super.key,
    required this.child,
    this.tap,
    this.color,
    this.pad = 18,
    this.radius = 22,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.panel,
    borderRadius: BorderRadius.circular(radius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: tap,
      child: Padding(padding: EdgeInsets.all(pad), child: child),
    ),
  );
}

class Frame extends StatelessWidget {
  final String title;
  final List<Widget> children, actions;
  final bool tab;
  const Frame(this.title, this.children, {super.key, this.actions = const [], this.tab = false});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: tab ? null : AppBar(title: Text(title), actions: actions),
    body: SafeArea(
      bottom: !tab,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              if (tab) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: style(30, weight: FontWeight.w800)),
                    ),
                    ...actions,
                  ],
                ),
                gap,
              ],
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

class Section extends StatelessWidget {
  final String title;
  final Widget? action;
  const Section(this.title, {super.key, this.action});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 21, bottom: 13),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: style(20, weight: FontWeight.w800)),
        ),
        ?action,
      ],
    ),
  );
}

class Hint extends StatelessWidget {
  final String text;
  final Color? color;
  const Hint(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext c) => Text(
    text,
    style: style(14, color: color ?? c.dim, weight: FontWeight.w500).copyWith(height: 1.5),
  );
}

class Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub;
  final VoidCallback? tap;
  final Widget? end;
  final Color? tone;
  const Tile(this.icon, this.title, {super.key, this.sub, this.tap, this.end, this.tone});
  @override
  Widget build(BuildContext c) => Sheet(
    pad: 15,
    tap: tap,
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: (tone ?? c.accent).withValues(alpha: .115),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: tone ?? c.accent),
        ),
        space,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: style(16)),
              if (sub != null) ...[const SizedBox(height: 3), Hint(sub!)],
            ],
          ),
        ),
        if (end != null) end! else if (tap != null) Icon(Icons.chevron_right_rounded, color: c.dim),
      ],
    ),
  );
}

class Primary extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback? onTap;
  const Primary(this.text, this.onTap, {super.key, this.icon = Icons.play_arrow_rounded});
  @override
  Widget build(BuildContext c) => FilledButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 23),
    label: Text(text, textAlign: TextAlign.center),
  );
}

class PickLogo extends StatelessWidget {
  final double size;
  const PickLogo({super.key, this.size = 34});
  @override
  Widget build(BuildContext c) => CustomPaint(size: Size.square(size), painter: _Mark());
}

class _Mark extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 100);
    final path = Path()
      ..moveTo(50, 96)
      ..cubicTo(32, 96, 2, 47, 5, 26)
      ..cubicTo(8, -3, 92, -3, 95, 26)
      ..cubicTo(98, 47, 68, 96, 50, 96);
    canvas.drawPath(path, Paint()..color = mint);
    for (int i = 0; i < 5; i++) {
      final h = [6, 15, 23, 12, 5][i].toDouble();
      canvas.drawLine(
        Offset(26 + 12.0 * i, 41 - h),
        Offset(26 + 12.0 * i, 41 + h),
        Paint()
          ..color = ink
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

class Meter extends StatelessWidget {
  final double fraction;
  const Meter(this.fraction, {super.key});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
    duration: c.motion,
    tween: Tween(begin: 0, end: fraction.clamp(0, 1)),
    builder: (_, v, _) => LinearProgressIndicator(
      value: v,
      minHeight: 7,
      borderRadius: BorderRadius.circular(7),
      color: c.accent,
      backgroundColor: c.layer,
    ),
  );
}
