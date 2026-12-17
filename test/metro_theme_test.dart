import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:banana_compass/theme/metro_theme.dart';

void main() {
  group('MetroAccent', () {
    test('banana is the default accent with black ink', () {
      expect(const MetroPrefs().accent, MetroAccent.banana);
      expect(MetroAccent.banana.color, const Color(0xFFF5C400));
      expect(MetroAccent.banana.onColor, Colors.black);
    });

    test('cobalt is available with white ink', () {
      expect(MetroAccent.cobalt.onColor, Colors.white);
    });

    test('fromStorage round-trips and falls back to banana', () {
      expect(MetroAccent.fromStorage('cobalt'), MetroAccent.cobalt);
      expect(MetroAccent.fromStorage('nope'), MetroAccent.banana);
      expect(MetroAccent.fromStorage(null), MetroAccent.banana);
    });
  });

  group('MetroPalette', () {
    test('dark background is the default', () {
      final palette = MetroPalette.fromPrefs(const MetroPrefs());
      expect(palette.dark, isTrue);
      expect(palette.background, const Color(0xFF000000));
      expect(palette.foreground, Colors.white);
      expect(palette.accent, const Color(0xFFF5C400));
    });

    test('light background flips foreground', () {
      final palette = MetroPalette.fromPrefs(
        const MetroPrefs(darkBackground: false),
      );
      expect(palette.dark, isFalse);
      expect(palette.background, Colors.white);
      expect(palette.foreground, Colors.black);
    });
  });

  testWidgets('MetroPivot shows labels and reports taps', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: metroThemeData(const MetroPrefs()),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return MetroPivot(
                labels: const ['compass', 'level', 'weather'],
                selectedIndex: selected,
                onSelected: (i) => setState(() => selected = i),
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('compass'), findsOneWidget);
    expect(find.text('level'), findsOneWidget);
    expect(find.text('weather'), findsOneWidget);
    await tester.tap(find.text('weather'));
    await tester.pump();
    expect(selected, 2);
  });

  testWidgets('MetroStatTile and appearance controls render', (tester) async {
    final settings = MetroThemeSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: metroThemeData(const MetroPrefs()),
        home: Scaffold(
          body: Column(
            children: [
              const MetroStatTile(
                label: 'Altitude',
                value: '358 m',
                accentTile: true,
              ),
              MetroAppearanceControls(settings: settings),
            ],
          ),
        ),
      ),
    );
    expect(find.text('358 m'), findsOneWidget);
    expect(find.text('Altitude'), findsOneWidget);
    expect(find.text('appearance'), findsOneWidget);
    expect(find.text('Dark background'), findsOneWidget);
    expect(find.text('Red light'), findsOneWidget);
    // Picking cobalt updates the in-memory prefs.
    await tester.tap(find.bySemanticsLabel('Cobalt accent'));
    await tester.pump();
    expect(settings.prefs.value.accent, MetroAccent.cobalt);
  });

  group('Red light', () {
    test('red light overrides accent and background', () {
      final palette = MetroPalette.fromPrefs(
        const MetroPrefs(redLight: true),
      );
      expect(palette.dark, isTrue);
      expect(palette.background, const Color(0xFF000000));
      expect(palette.accent, const Color(0xFFFF3B30));
      expect(palette.foreground, const Color(0xFFFFD7D7));
    });

    test('first Metro launch honors the old Light theme', () async {
      SharedPreferences.setMockInitialValues({'settings_theme': 1});
      final settings = MetroThemeSettings();
      await settings.load();
      expect(settings.prefs.value.darkBackground, isFalse);
      expect(settings.prefs.value.redLight, isFalse);
    });

    test('first Metro launch honors the old Red Light theme', () async {
      SharedPreferences.setMockInitialValues({'settings_theme': 3});
      final settings = MetroThemeSettings();
      await settings.load();
      expect(settings.prefs.value.redLight, isTrue);
    });

    test('saved Metro prefs win over the old theme', () async {
      SharedPreferences.setMockInitialValues({
        'settings_theme': 3,
        'metro_dark_background': true,
        'metro_red_light': false,
        'metro_accent': 'cobalt',
      });
      final settings = MetroThemeSettings();
      await settings.load();
      expect(settings.prefs.value.redLight, isFalse);
      expect(settings.prefs.value.accent, MetroAccent.cobalt);
    });
  });
}
