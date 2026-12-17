import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'models/app_state.dart';
import 'models/settings.dart';
import 'screens/compass_screen.dart';
import 'screens/level_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/weather_screen.dart';
import 'services/purchase_service.dart';
import 'theme/metro_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings();
  final metroSettings = MetroThemeSettings();
  final purchaseService = PurchaseService();
  final appState = AppState();
  // Never blocks startup: a store failure just leaves the app free tier,
  // and settings fall back to the defaults.
  unawaited(settings.load());
  unawaited(metroSettings.load());
  unawaited(purchaseService.initialize());
  unawaited(appState.start());
  runApp(BananaCompassApp(
    settings: settings,
    metroSettings: metroSettings,
    purchaseService: purchaseService,
    appState: appState,
  ));
}

class BananaCompassApp extends StatelessWidget {
  const BananaCompassApp({
    super.key,
    required this.settings,
    required this.metroSettings,
    required this.purchaseService,
    required this.appState,
  });

  final AppSettings settings;
  final MetroThemeSettings metroSettings;
  final PurchaseService purchaseService;
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MetroPrefs>(
      valueListenable: metroSettings.prefs,
      builder: (context, prefs, _) {
        return MaterialApp(
          title: 'Banana Compass',
          debugShowCheckedModeBanner: false,
          theme: metroThemeData(prefs),
          home: HomeScreen(
            settings: settings,
            metroSettings: metroSettings,
            purchaseService: purchaseService,
            appState: appState,
          ),
        );
      },
    );
  }
}

/// Metro pivot navigation: compass / level / weather, with Settings
/// in the header. IndexedStack keeps every tab alive so sensor
/// streams don't restart on a pivot tap.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.settings,
    required this.metroSettings,
    required this.purchaseService,
    required this.appState,
  });

  final AppSettings settings;
  final MetroThemeSettings metroSettings;
  final PurchaseService purchaseService;
  final AppState appState;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.appState.addListener(_onAppStateChanged);
    widget.purchaseService.isPremium.addListener(_onPremiumChanged);
    _applyRefreshRate();
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  void _onPremiumChanged() => _applyRefreshRate();

  void _applyRefreshRate() {
    final fast = widget.settings.fastRefresh &&
        widget.purchaseService.isPremium.value;
    widget.appState.altitudeService.setFastRefresh(fast);
    widget.appState.startWeatherTimer(fastRefresh: fast);
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onAppStateChanged);
    widget.purchaseService.isPremium.removeListener(_onPremiumChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.metro;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
              child: Row(
                children: [
                  const Expanded(child: MetroAppTitle()),
                  ValueListenableBuilder<bool>(
                    valueListenable: widget.purchaseService.isPremium,
                    builder: (context, isPremium, _) {
                      if (!isPremium) return const SizedBox.shrink();
                      return Icon(Icons.star, color: palette.accent);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    tooltip: 'Settings',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SettingsScreen(
                          settings: widget.settings,
                          metroSettings: widget.metroSettings,
                          purchaseService: widget.purchaseService,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
              child: MetroPivot(
                labels: const ['compass', 'level', 'weather'],
                selectedIndex: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  CompassScreen(
                    settings: widget.settings,
                    purchaseService: widget.purchaseService,
                    appState: widget.appState,
                  ),
                  LevelScreen(
                    levelService: widget.appState.levelService,
                  ),
                  WeatherScreen(
                    settings: widget.settings,
                    purchaseService: widget.purchaseService,
                    appState: widget.appState,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
