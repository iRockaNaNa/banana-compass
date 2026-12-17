import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metro (Windows Phone) design language for Banana Compass.
///
/// Same system as Chance of Bananas and the Nanatech website Metro
/// redesign, so the apps match: flat Live Tiles, pivot navigation,
/// big light typography, minimal chrome, and a pickable accent color.
/// Banana yellow is the default accent (black ink on it), cobalt is in
/// the picker like the website. Background is dark by default, light
/// is one tap away in Settings — the same two choices Windows
/// Phone offered. Personalization is free for everyone. The old
/// Red Light night-vision theme survives as a switch here: red on
/// black, so it doesn't wreck dark-adapted eyes. Metro dark is
/// already pure black, so the old AMOLED theme needs no successor.

/// One pickable accent color, Windows Phone style.
enum MetroAccent {
  banana('Banana', Color(0xFFF5C400)),
  cobalt('Cobalt', Color(0xFF0050EF)),
  teal('Teal', Color(0xFF00ABA9)),
  magenta('Magenta', Color(0xFFD80073)),
  lime('Lime', Color(0xFF60A917)),
  orange('Orange', Color(0xFFFA6800)),
  purple('Purple', Color(0xFF6A00FF)),
  crimson('Crimson', Color(0xFFA20025));

  const MetroAccent(this.label, this.color);

  final String label;
  final Color color;

  /// Ink that stays readable on this accent (black on banana, white
  /// on the deeper accents).
  Color get onColor =>
      color.computeLuminance() > 0.35 ? Colors.black : Colors.white;

  static MetroAccent fromStorage(String? name) {
    for (final accent in MetroAccent.values) {
      if (accent.name == name) return accent;
    }
    return MetroAccent.banana;
  }
}

/// The user's Metro choices: accent + dark/light background.
class MetroPrefs {
  const MetroPrefs({
    this.accent = MetroAccent.banana,
    this.darkBackground = true,
    this.redLight = false,
  });

  final MetroAccent accent;
  final bool darkBackground;

  /// Night-vision mode: red on black, overrides accent/background.
  final bool redLight;

  MetroPrefs copyWith({
    MetroAccent? accent,
    bool? darkBackground,
    bool? redLight,
  }) {
    return MetroPrefs(
      accent: accent ?? this.accent,
      darkBackground: darkBackground ?? this.darkBackground,
      redLight: redLight ?? this.redLight,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MetroPrefs &&
      other.accent == accent &&
      other.darkBackground == darkBackground &&
      other.redLight == redLight;

  @override
  int get hashCode => Object.hash(accent, darkBackground, redLight);
}

/// Persists [MetroPrefs] on the device. Never throws — defaults stand on any failure.
class MetroThemeSettings {
  static const _accentKey = 'metro_accent';
  static const _darkKey = 'metro_dark_background';
  static const _redKey = 'metro_red_light';

  /// Current choices; the app rebuilds its theme when this changes.
  final ValueNotifier<MetroPrefs> prefs = ValueNotifier(const MetroPrefs());

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      var dark = sp.getBool(_darkKey);
      var red = sp.getBool(_redKey);
      if (dark == null && red == null) {
        // First Metro launch: honor the pre-Metro theme choice
        // (settings_theme: 1 = Light, 3 = Red Light) so nobody's
        // look changes out from under them more than it has to.
        final oldTheme = sp.getInt('settings_theme');
        if (oldTheme == 1) dark = false;
        if (oldTheme == 3) red = true;
      }
      prefs.value = MetroPrefs(
        accent: MetroAccent.fromStorage(sp.getString(_accentKey)),
        darkBackground: dark ?? true,
        redLight: red ?? false,
      );
    } catch (_) {
      // Defaults stand: banana accent on dark.
    }
  }

  Future<void> setAccent(MetroAccent accent) async {
    prefs.value = prefs.value.copyWith(accent: accent);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_accentKey, accent.name);
    } catch (_) {
      // In-memory value still stands for this session.
    }
  }

  Future<void> setDarkBackground(bool dark) async {
    prefs.value = prefs.value.copyWith(darkBackground: dark);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_darkKey, dark);
    } catch (_) {
      // In-memory value still stands for this session.
    }
  }

  Future<void> setRedLight(bool red) async {
    prefs.value = prefs.value.copyWith(redLight: red);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_redKey, red);
    } catch (_) {
      // In-memory value still stands for this session.
    }
  }

  void dispose() => prefs.dispose();
}

/// The resolved Metro colors for the current theme, carried as a
/// ThemeExtension so every screen reads the same palette.
class MetroPalette extends ThemeExtension<MetroPalette> {
  const MetroPalette({
    required this.accent,
    required this.onAccent,
    required this.background,
    required this.foreground,
    required this.muted,
    required this.tile,
    required this.dark,
  });

  final Color accent;
  final Color onAccent;

  /// Page background: near-black or white, Windows Phone style.
  final Color background;

  /// Primary text on [background].
  final Color foreground;

  /// Secondary text on [background].
  final Color muted;

  /// Neutral tile surface (stats, locked cards, search field).
  final Color tile;

  final bool dark;

  factory MetroPalette.fromPrefs(MetroPrefs prefs) {
    if (prefs.redLight) {
      return const MetroPalette(
        accent: Color(0xFFFF3B30),
        onAccent: Colors.black,
        background: Color(0xFF000000),
        foreground: Color(0xFFFFD7D7),
        muted: Color(0xFFB08080),
        tile: Color(0xFF1A0505),
        dark: true,
      );
    }
    final dark = prefs.darkBackground;
    return MetroPalette(
      accent: prefs.accent.color,
      onAccent: prefs.accent.onColor,
      background: dark ? const Color(0xFF000000) : Colors.white,
      foreground: dark ? Colors.white : Colors.black,
      muted: dark ? const Color(0xFFB3B3B3) : const Color(0xFF595959),
      tile: dark ? const Color(0xFF1F1F1F) : const Color(0xFFF2F2F2),
      dark: dark,
    );
  }

  /// Fallback so widgets still render under a plain MaterialApp
  /// (widget tests, previews): banana on dark, the app default.
  static const fallback = MetroPalette(
    accent: Color(0xFFF5C400),
    onAccent: Colors.black,
    background: Color(0xFF000000),
    foreground: Colors.white,
    muted: Color(0xFFB3B3B3),
    tile: Color(0xFF1F1F1F),
    dark: true,
  );

  @override
  MetroPalette copyWith({
    Color? accent,
    Color? onAccent,
    Color? background,
    Color? foreground,
    Color? muted,
    Color? tile,
    bool? dark,
  }) {
    return MetroPalette(
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      muted: muted ?? this.muted,
      tile: tile ?? this.tile,
      dark: dark ?? this.dark,
    );
  }

  @override
  MetroPalette lerp(ThemeExtension<MetroPalette>? other, double t) {
    if (other is! MetroPalette) return this;
    return MetroPalette(
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      tile: Color.lerp(tile, other.tile, t)!,
      dark: t < 0.5 ? dark : other.dark,
    );
  }
}

/// `context.metro` — the current palette, with a safe fallback.
extension MetroContext on BuildContext {
  MetroPalette get metro =>
      Theme.of(this).extension<MetroPalette>() ?? MetroPalette.fallback;
}

/// Builds the app ThemeData from the user's Metro choices: flat,
/// square corners everywhere, light-weight display type, accent
/// buttons. No shadows, no gradients — Metro is flat.
ThemeData metroThemeData(MetroPrefs prefs) {
  final palette = MetroPalette.fromPrefs(prefs);
  final brightness = palette.dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: palette.accent,
    brightness: brightness,
  ).copyWith(
    primary: palette.accent,
    onPrimary: palette.onAccent,
    surface: palette.background,
    onSurface: palette.foreground,
  );
  const square = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.foreground,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: palette.foreground,
        fontSize: 28,
        fontWeight: FontWeight.w300,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.tile,
      elevation: 0,
      shape: square,
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        shape: square,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.foreground,
        side: BorderSide(color: palette.muted),
        shape: square,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.dark ? palette.accent : palette.foreground,
        shape: square,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onAccent
            : palette.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : palette.tile,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : palette.muted,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.accent),
    dividerTheme: DividerThemeData(color: palette.tile, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.tile,
      contentTextStyle: TextStyle(color: palette.foreground),
      shape: square,
      behavior: SnackBarBehavior.floating,
    ),
    textTheme: TextTheme(
      displayLarge: TextStyle(
        color: palette.foreground,
        fontWeight: FontWeight.w200,
      ),
      headlineLarge: TextStyle(
        color: palette.foreground,
        fontWeight: FontWeight.w300,
      ),
      titleLarge: TextStyle(
        color: palette.foreground,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: palette.foreground),
      bodyMedium: TextStyle(color: palette.foreground),
      bodySmall: TextStyle(color: palette.muted),
    ),
  );
}

/// Windows Phone pivot header: big lowercase labels, the selected one
/// in full foreground, the rest muted. Tap to switch. Labels stay
/// large and readable — one clear choice at a time.
class MetroPivot extends StatelessWidget {
  const MetroPivot({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.metro;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 22),
              child: GestureDetector(
                onTap: () => onSelected(i),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                      color: i == selectedIndex
                          ? palette.foreground
                          : palette.muted.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small all-caps app title, Windows Phone style ("BANANA COMPASS").
class MetroAppTitle extends StatelessWidget {
  const MetroAppTitle({super.key, this.text = 'BANANA COMPASS'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        letterSpacing: 2.5,
        fontWeight: FontWeight.w600,
        color: context.metro.muted,
      ),
    );
  }
}

/// Flat Live Tile stat block: huge light value over a small label.
/// [accentTile] wears the accent color (black/white ink picked for
/// readability); otherwise a neutral tile with foreground ink.
class MetroStatTile extends StatelessWidget {
  const MetroStatTile({
    super.key,
    required this.label,
    required this.value,
    this.accentTile = false,
    this.valueFontSize = 40,
  });

  final String label;
  final String value;
  final bool accentTile;
  final double valueFontSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.metro;
    final ink = accentTile ? palette.onAccent : palette.foreground;
    return Container(
      color: accentTile ? palette.accent : palette.tile,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: valueFontSize,
              fontWeight: FontWeight.w200,
              height: 1.05,
              color: ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: accentTile ? ink : palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Accent swatches + dark/light background switch, Windows Phone
/// personalization. Free for everyone — it is the app's look.
class MetroAppearanceControls extends StatelessWidget {
  const MetroAppearanceControls({super.key, required this.settings});

  final MetroThemeSettings settings;

  @override
  Widget build(BuildContext context) {
    final palette = context.metro;
    return ValueListenableBuilder<MetroPrefs>(
      valueListenable: settings.prefs,
      builder: (context, prefs, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'appearance',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w300,
                color: palette.foreground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Accent color',
              style: TextStyle(fontSize: 16, color: palette.muted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final accent in MetroAccent.values)
                  GestureDetector(
                    onTap: () => settings.setAccent(accent),
                    child: Semantics(
                      label: '${accent.label} accent',
                      selected: accent == prefs.accent,
                      button: true,
                      child: Container(
                        width: 44,
                        height: 44,
                        color: accent.color,
                        child: accent == prefs.accent
                            ? Icon(Icons.check, color: accent.onColor)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Dark background',
                    style: TextStyle(fontSize: 16, color: palette.foreground),
                  ),
                ),
                Switch(
                  value: prefs.darkBackground,
                  onChanged: settings.setDarkBackground,
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Red light',
                        style: TextStyle(
                          fontSize: 16,
                          color: palette.foreground,
                        ),
                      ),
                      Text(
                        'Red on black — keeps your night vision.',
                        style: TextStyle(fontSize: 13, color: palette.muted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: prefs.redLight,
                  onChanged: settings.setRedLight,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
