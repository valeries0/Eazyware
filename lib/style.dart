import 'package:material_ui/material_ui.dart';

ThemeData theme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff006c60),
    brightness: b,
  ).copyWith(primary: dark ? const Color(0xff69e1c8) : const Color(0xff007962));
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: dark
        ? const Color(0xff071e2b)
        : const Color(0xfff5f7fa),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: scheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
  );
}

const navy = Color(0xff102a36),
    mint = Color(0xff80f4ca),
    amber = Color(0xffffae32);
Widget heading(String text, {double size = 19, Color? color}) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color,
    letterSpacing: -.35,
  ),
);
Widget panel(Widget child, {bool dark = false, double pad = 12}) => Builder(
  builder: (ctx) => Container(
    padding: EdgeInsets.all(pad),
    decoration: BoxDecoration(
      color: dark ? navy : Theme.of(ctx).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: Theme.of(ctx).colorScheme.outlineVariant.withValues(alpha: .48),
      ),
    ),
    child: dark
        ? DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: IconTheme(
              data: const IconThemeData(color: mint),
              child: child,
            ),
          )
        : Material(type: MaterialType.transparency, child: child),
  ),
);
Widget stack(List<Widget> items, {double gap = 8}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: gap,
  mainAxisSize: MainAxisSize.min,
  children: items,
);
Widget flow(List<Widget> items, {Object? id}) => ListView(
  key: ValueKey(id),
  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
  children: [
    for (final w in items)
      Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
  ],
);
Widget action(
  String label,
  IconData icon,
  VoidCallback? tap, {
  bool light = false,
}) => FilledButton.icon(
  style: light
      ? FilledButton.styleFrom(backgroundColor: mint, foregroundColor: navy)
      : null,
  onPressed: tap,
  icon: Icon(icon),
  label: Text(
    label,
    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
  ),
);
Widget dock(Widget child) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
  child: SizedBox(width: double.infinity, child: child),
);
(Color, Color) _statusColors(BuildContext context, bool alert, bool bad) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (bad) {
    return dark
        ? (const Color(0xff49272e), const Color(0xffffb8bb))
        : (const Color(0xffffe9e9), const Color(0xff9c2330));
  }
  if (alert) {
    return dark
        ? (const Color(0xff44351e), const Color(0xffffd28c))
        : (const Color(0xfffff1d6), const Color(0xff814600));
  }
  return dark
      ? (const Color(0xff123e38), mint)
      : (const Color(0xffe0f6ef), const Color(0xff00604f));
}

Widget badge(String text, {bool alert = false, bool bad = false}) => Builder(
  builder: (context) {
    final (bg, ink) = _statusColors(context, alert, bad);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink),
      ),
    );
  },
);

Widget stockBadge(
  int stock,
  int threshold,
  String label, {
  bool detail = false,
}) => Builder(
  builder: (context) {
    final (bg, ink) = _statusColors(context, stock <= threshold, stock == 0);
    return Container(
      width: detail ? 110 : 66,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ink,
              fontSize: 12,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$stock',
              style: TextStyle(
                color: ink,
                fontSize: 19,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  },
);
