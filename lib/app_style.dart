import 'package:material_ui/material_ui.dart';

/// One place to change the heading typeface. Drop a font such as Newsreader,
/// Fraunces or Source Serif into pubspec.yaml and set its family name here.
const _serifFamily = 'Georgia';
const _serifFallback = <String>['Noto Serif', 'Times New Roman', 'serif'];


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

/// The colours of one palette in one brightness.
class LafzColors {
  const LafzColors({
    required this.seed,
    required this.paper,
    required this.surface,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outlineVariant,
  });

  final Color seed;
  final Color paper;
  final Color surface;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outlineVariant;
}

const _sepiaLight = LafzColors(
  seed: Color(0xFF9A6233),
  paper: Color(0xFFF7F2E8),
  surface: Colors.white,
  primary: Color(0xFF8C5426),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFF2E2C0),
  onPrimaryContainer: Color(0xFF3A2410),
  onSurface: Color(0xFF2A1C12),
  onSurfaceVariant: Color(0xFF7A6A5C),
  outlineVariant: Color(0xFFE6DCCB),
);
const _sepiaDark = LafzColors(
  seed: Color(0xFF9A6233),
  paper: Color(0xFF100D0A),
  surface: Color(0xFF1B1510),
  primary: Color(0xFFE6AD5C),
  onPrimary: Color(0xFF2A1A0A),
  primaryContainer: Color(0xFF3A2B1B),
  onPrimaryContainer: Color(0xFFF5E6CB),
  onSurface: Color(0xFFF1E8DA),
  onSurfaceVariant: Color(0xFFB9AA99),
  outlineVariant: Color(0xFF3A2F25),
);
const _blackDark = LafzColors(
  seed: Color(0xFF888888),
  paper: Color(0xFF000000),
  surface: Color(0xFF0E0E0E),
  primary: Color(0xFFE8E8E8),
  onPrimary: Color(0xFF111111),
  primaryContainer: Color(0xFF1C1C1C),
  onPrimaryContainer: Color(0xFFF2F2F2),
  onSurface: Color(0xFFEDEDED),
  onSurfaceVariant: Color(0xFF9A9A9A),
  outlineVariant: Color(0xFF262626),
);
const _whiteLight = LafzColors(
  seed: Color(0xFF666666),
  paper: Color(0xFFFFFFFF),
  surface: Color(0xFFF5F5F5),
  primary: Color(0xFF222222),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFECECEC),
  onPrimaryContainer: Color(0xFF1A1A1A),
  onSurface: Color(0xFF161616),
  onSurfaceVariant: Color(0xFF6B6B6B),
  outlineVariant: Color(0xFFE3E3E3),
);
const _forestLight = LafzColors(
  seed: Color(0xFF2F6B3F),
  paper: Color(0xFFF2F5EE),
  surface: Colors.white,
  primary: Color(0xFF2F6B3F),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFD8EAD2),
  onPrimaryContainer: Color(0xFF12301A),
  onSurface: Color(0xFF18261C),
  onSurfaceVariant: Color(0xFF5F6F63),
  outlineVariant: Color(0xFFD9E2D6),
);
const _forestDark = LafzColors(
  seed: Color(0xFF2F6B3F),
  paper: Color(0xFF0B120D),
  surface: Color(0xFF131C15),
  primary: Color(0xFF7FC48F),
  onPrimary: Color(0xFF0C2414),
  primaryContainer: Color(0xFF1F3524),
  onPrimaryContainer: Color(0xFFD6F0DB),
  onSurface: Color(0xFFE4EEE5),
  onSurfaceVariant: Color(0xFF9DB0A1),
  outlineVariant: Color(0xFF25372A),
);
const _oceanLight = LafzColors(
  seed: Color(0xFF1F5F99),
  paper: Color(0xFFEEF3F8),
  surface: Colors.white,
  primary: Color(0xFF1F5F99),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFD3E4F5),
  onPrimaryContainer: Color(0xFF0F2A44),
  onSurface: Color(0xFF14212E),
  onSurfaceVariant: Color(0xFF5A6C7E),
  outlineVariant: Color(0xFFD5E0EB),
);
const _oceanDark = LafzColors(
  seed: Color(0xFF1F5F99),
  paper: Color(0xFF0A1018),
  surface: Color(0xFF111A25),
  primary: Color(0xFF6FB1EA),
  onPrimary: Color(0xFF081C30),
  primaryContainer: Color(0xFF1B3047),
  onPrimaryContainer: Color(0xFFD3E7FA),
  onSurface: Color(0xFFE3EDF7),
  onSurfaceVariant: Color(0xFF9AAEC2),
  outlineVariant: Color(0xFF23364B),
);
const _roseLight = LafzColors(
  seed: Color(0xFF9B3556),
  paper: Color(0xFFF8EFF1),
  surface: Colors.white,
  primary: Color(0xFF9B3556),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFF5D9E2),
  onPrimaryContainer: Color(0xFF40111F),
  onSurface: Color(0xFF2A161C),
  onSurfaceVariant: Color(0xFF7A606A),
  outlineVariant: Color(0xFFEBD5DB),
);
const _roseDark = LafzColors(
  seed: Color(0xFF9B3556),
  paper: Color(0xFF140B0F),
  surface: Color(0xFF1E1318),
  primary: Color(0xFFE58BA9),
  onPrimary: Color(0xFF3A0F20),
  primaryContainer: Color(0xFF3D1E2A),
  onPrimaryContainer: Color(0xFFF8DCE5),
  onSurface: Color(0xFFF3E5EA),
  onSurfaceVariant: Color(0xFFB9A0AA),
  outlineVariant: Color(0xFF3A2530),
);

/// The six colour themes. Black and White set the light or dark look
/// themselves; the others follow the Dark mode setting.
enum LafzPalette {
  sepia('Sepia', null, _sepiaLight, _sepiaDark),
  black('Black', Brightness.dark, _blackDark, _blackDark),
  white('White', Brightness.light, _whiteLight, _whiteLight),
  forest('Forest', null, _forestLight, _forestDark),
  ocean('Ocean', null, _oceanLight, _oceanDark),
  rose('Rose', null, _roseLight, _roseDark);

  const LafzPalette(this.label, this.forcedBrightness, this.light, this.dark);

  final String label;
  final Brightness? forcedBrightness;
  final LafzColors light;
  final LafzColors dark;

  LafzColors colors(Brightness brightness) =>
      (forcedBrightness ?? brightness) == Brightness.dark ? dark : light;

  static LafzPalette fromName(String? name) => values.firstWhere(
    (palette) => palette.name == name,
    orElse: () => sepia,
  );
}

/// Background of the Word of the Day card, taken from the active palette.
List<Color> lafzCardGradient(ColorScheme scheme) {
  final base = scheme.primaryContainer;
  if (scheme.brightness == Brightness.dark) {
    return [
      Color.lerp(base, scheme.surface, 0.30)!,
      Color.lerp(base, scheme.surface, 0.80)!,
    ];
  }
  return [
    Color.lerp(base, Colors.white, 0.35)!,
    Color.lerp(base, scheme.primary, 0.14)!,
  ];
}

ThemeData lafzTheme(
  Brightness brightness, {
  LafzPalette palette = LafzPalette.sepia,
}) {
  final effective = palette.forcedBrightness ?? brightness;
  final c = palette.colors(effective);
  final scheme = ColorScheme.fromSeed(
    seedColor: c.seed,
    brightness: effective,
  ).copyWith(
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primaryContainer,
    onPrimaryContainer: c.onPrimaryContainer,
    surface: c.surface,
    onSurface: c.onSurface,
    onSurfaceVariant: c.onSurfaceVariant,
    outlineVariant: c.outlineVariant,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.paper,
    dividerColor: scheme.outlineVariant,
    appBarTheme: AppBarTheme(
      backgroundColor: c.paper,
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
      backgroundColor: c.paper,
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
