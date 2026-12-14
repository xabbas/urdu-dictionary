import 'package:material_ui/material_ui.dart';

/// One place to change the heading typeface. Drop a font such as Newsreader,
/// Fraunces or Source Serif into pubspec.yaml and set its family name here.
const _serifFamily = 'Georgia';
const _serifFallback = <String>['Noto Serif', 'Times New Roman', 'serif'];

const _paperLight = Color(0xFFF7F2E8);
const _paperDark = Color(0xFF100D0A);

TextStyle serifStyle(
  TextStyle? base, {
  FontWeight? fontWeight,
  FontStyle? fontStyle,
  double? fontSize,
  double? height,
  double? letterSpacing,
  Color? color,
}) {
  return (base ?? const TextStyle()).copyWith(
    fontFamily: _serifFamily,
    fontFamilyFallback: _serifFallback,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    fontSize: fontSize,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
  );
}

/// Flat, hairline-bordered surface used for cards and grouped lists.
ShapeBorder cardShape(ColorScheme scheme, {double radius = 22}) {
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(color: scheme.outlineVariant),
  );
}

ThemeData lafzTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF9A6233),
    brightness: brightness,
  ).copyWith(
    primary: isLight ? const Color(0xFF8C5426) : const Color(0xFFE6AD5C),
    onPrimary: isLight ? Colors.white : const Color(0xFF2A1A0A),
    primaryContainer: isLight
        ? const Color(0xFFF2E2C0)
        : const Color(0xFF3A2B1B),
    onPrimaryContainer: isLight
        ? const Color(0xFF3A2410)
        : const Color(0xFFF5E6CB),
    surface: isLight ? Colors.white : const Color(0xFF1B1510),
    onSurface: isLight ? const Color(0xFF2A1C12) : const Color(0xFFF1E8DA),
    onSurfaceVariant: isLight
        ? const Color(0xFF7A6A5C)
        : const Color(0xFFB9AA99),
    outlineVariant: isLight
        ? const Color(0xFFE6DCCB)
        : const Color(0xFF3A2F25),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: isLight ? _paperLight : _paperDark,
    dividerColor: scheme.outlineVariant,
    appBarTheme: AppBarTheme(
      backgroundColor: isLight ? _paperLight : _paperDark,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: serifStyle(
        null,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: isLight ? _paperLight : _paperDark,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.onSurface.withValues(alpha: 0.10),
      indicatorShape: const StadiumBorder(),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 25,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    chipTheme: ChipThemeData(
      selectedColor: scheme.primaryContainer,
      showCheckmark: false,
      backgroundColor: scheme.surface,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(color: scheme.onSurface),
    ),
  );
}

/// Right-to-left Urdu text that works inside left-to-right layouts.
class UrduText extends StatelessWidget {
  const UrduText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.center,
    this.maxLines,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    );
  }
}

/// Short fade-and-drift page transition used for every screen. The next page
/// is built and painted on the first frame of the transition, so a screen
/// change never waits on anything.
class LafzRoute<T> extends PageRouteBuilder<T> {
  LafzRoute({required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 190),
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}
