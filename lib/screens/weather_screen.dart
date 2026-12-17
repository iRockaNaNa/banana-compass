import 'package:material_ui/material_ui.dart';

import '../models/app_state.dart';
import '../models/settings.dart';
import '../models/weather_data.dart';
import '../services/premium.dart';
import '../theme/metro_theme.dart';
import '../services/purchase_service.dart';
import '../utils/coordinates.dart';
import '../widgets/hourly_chart.dart';
import 'paywall_screen.dart';

/// The weather tab: current conditions and the hourly forecast (free),
/// plus the advanced chart and extended metrics (Premium).
/// Weather comes from Open-Meteo for the GPS position — no API key,
/// and it works on web too.
class WeatherScreen extends StatelessWidget {
  const WeatherScreen({
    super.key,
    required this.settings,
    required this.purchaseService,
    required this.appState,
  });

  final AppSettings settings;
  final PurchaseService purchaseService;
  final AppState appState;

  double _displayTemp(double tempC) =>
      settings.useFahrenheit ? tempC * 9 / 5 + 32 : tempC;

  String _tempUnit() => settings.useFahrenheit ? '°F' : '°C';

  String _windSpeed(double kmh) => settings.useFahrenheit
      ? '${(kmh * 0.621371).round()} mph'
      : '${kmh.round()} km/h';

  String _visibility(double meters) {
    if (settings.useFeet) {
      return '${(meters * 3.28084 / 5280).toStringAsFixed(1)} mi';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final weather = appState.weather;
        return RefreshIndicator(
          onRefresh: () => appState.refreshWeather(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (appState.weatherLoading && weather == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (weather == null)
                  _buildEmpty(context)
                else ...[
                  _buildCurrent(context, weather),
                  const SizedBox(height: 16),
                  _buildHourlyList(context, weather),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<bool>(
                    valueListenable: purchaseService.isPremium,
                    builder: (context, isPremium, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildChartSection(context, weather, isPremium),
                          const SizedBox(height: 16),
                          _buildExtendedMetrics(context, weather, isPremium),
                        ],
                      );
                    },
                  ),
                ],
                if (appState.error != null && weather == null)
                  _buildError(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No weather yet',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 6),
            Text(
              appState.error ??
                  'Turn on location to see the weather where you are.',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => appState.refreshLocationAndWeather(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            appState.error ?? 'Weather unavailable.',
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrent(BuildContext context, WeatherData weather) {
    final current = weather.current;
    final palette = context.metro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                weather.cityName,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh weather',
              onPressed: () => appState.refreshWeather(),
            ),
          ],
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${_displayTemp(current.temperatureC).round()}'
                    '${_tempUnit()}',
              ),
              TextSpan(
                text: '  ${current.description}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w300,
                  color: palette.accent,
                ),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w200),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MetroStatTile(
                label: 'Wind',
                value: '${_windSpeed(current.windSpeedKmh)} '
                    '${cardinalName(current.windDirectionDeg)}',
                accentTile: true,
                valueFontSize: 24,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetroStatTile(
                label: 'Humidity',
                value: '${current.humidity}%',
                valueFontSize: 24,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetroStatTile(
                label: 'Pressure',
                value: '${current.pressureHpa.round()} hPa',
                valueFontSize: 24,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHourlyList(BuildContext context, WeatherData weather) {
    final hours = weather.hourly.take(12).toList();
    if (hours.isEmpty) return const SizedBox.shrink();
    final palette = context.metro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'hourly',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: hours.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final h = hours[i];
              final isNow = i == 0;
              final ink = isNow ? palette.onAccent : palette.foreground;
              return Container(
                width: 84,
                padding: const EdgeInsets.all(10),
                color: isNow ? palette.accent : palette.tile,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isNow ? 'now' : '${h.time.hour}:00',
                      style: TextStyle(
                        fontSize: 12,
                        color: isNow ? ink : palette.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_displayTemp(h.temperatureC).round()}°',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w200,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      weatherCodeDescription(h.weatherCode),
                      style: TextStyle(fontSize: 11, color: ink),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChartSection(
    BuildContext context,
    WeatherData weather,
    bool isPremium,
  ) {
    final locked =
        PremiumRules.isChartsLocked(isPremium: isPremium);
    if (locked) {
      return _lockedCard(
        context,
        title: 'Advanced forecast chart',
        body: 'Premium shows the next 24 hours as a chart instead of a '
            'list.',
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'next 24 hours',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w300),
                ),
                const SizedBox(width: 8),
                Icon(Icons.star, size: 16, color: context.metro.accent),
              ],
            ),
            const SizedBox(height: 12),
            HourlyChart(
              hourly: weather.hourly,
              useFahrenheit: settings.useFahrenheit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExtendedMetrics(
    BuildContext context,
    WeatherData weather,
    bool isPremium,
  ) {
    final locked = PremiumRules.isExtendedMetricsLocked(isPremium: isPremium);
    if (locked) {
      return _lockedCard(
        context,
        title: 'Extended metrics',
        body: 'Premium adds Feels Like, Dew Point, Visibility, and Air '
            'Quality.',
      );
    }
    final current = weather.current;
    final air = weather.airQuality;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'extended metrics',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w300),
                ),
                const SizedBox(width: 8),
                Icon(Icons.star, size: 16, color: context.metro.accent),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _metric(
                  context,
                  'Feels Like',
                  '${_displayTemp(current.apparentC).round()}${_tempUnit()}',
                ),
                _metric(
                  context,
                  'Dew Point',
                  '${_displayTemp(current.dewPointC).round()}${_tempUnit()}',
                ),
                _metric(context, 'Visibility', _visibility(current.visibilityM)),
                if (air != null)
                  _metric(
                    context,
                    'Air Quality',
                    '${air.usAqi.round()} · ${air.label}',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(BuildContext context, String label, String value) {
    return SizedBox(
      width: 150,
      child: MetroStatTile(label: label, value: value, valueFontSize: 26),
    );
  }

  Widget _lockedCard(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.lock, color: context.metro.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
            TextButton(
              onPressed: () => PaywallScreen.open(context, purchaseService),
              child: const Text('Go Premium'),
            ),
          ],
        ),
      ),
    );
  }
}
