import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_state.dart';
import '../models/settings.dart';
import '../services/altitude_service.dart';
import '../services/compass_service.dart';
import '../services/premium.dart';
import '../services/purchase_service.dart';
import '../theme/metro_theme.dart';
import '../utils/coordinates.dart';
import '../widgets/compass_rose.dart';

/// The compass tab: the rose, the heading in big numbers, coordinates,
/// and altitude + pressure. On a desktop browser there is no
/// magnetometer, so the rose draws without a needle and says so —
/// coordinates and weather still work there.
class CompassScreen extends StatelessWidget {
  const CompassScreen({
    super.key,
    required this.settings,
    required this.purchaseService,
    required this.appState,
  });

  final AppSettings settings;
  final PurchaseService purchaseService;
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CompassReading>(
      stream: appState.compassService.readings,
      builder: (context, snapshot) {
        final reading = snapshot.data;
        return ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                children: [
                  _buildNorthToggle(context),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<bool>(
                    valueListenable: purchaseService.isPremium,
                    builder: (context, isPremium, _) {
                      final wind = appState.weather?.current;
                      return CompassRose(
                        heading: _displayHeading(reading),
                        shape: settings.compassShape,
                        accent: context.metro.accent,
                        windDirectionDeg: wind?.windDirectionDeg,
                        showWind: isPremium &&
                            wind != null &&
                            !PremiumRules.isWindIndicatorLocked(
                              isPremium: isPremium,
                            ),
                        size: 300,
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildHeadingReadout(context, reading),
                  const SizedBox(height: 16),
                  _buildCoordinatesCard(context),
                  const SizedBox(height: 12),
                  _buildAltitudeCard(context),
                  if (reading != null && !reading.headingAvailable)
                    _buildNoCompassCard(context),
                  if (appState.error != null &&
                      appState.position == null)
                    _buildLocationErrorCard(context),
                ],
              ),
            );
          },
        );
      },
    );
  }

  double? _displayHeading(CompassReading? reading) {
    if (reading == null || !reading.headingAvailable) return null;
    return settings.northMode == NorthMode.trueNorth
        ? reading.trueHeading
        : reading.magneticHeading;
  }

  Widget _buildNorthToggle(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _toggleButton(
            context,
            label: 'True North',
            selected: settings.northMode == NorthMode.trueNorth,
            onTap: () => settings.setNorthMode(NorthMode.trueNorth),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _toggleButton(
            context,
            label: 'Magnetic',
            selected: settings.northMode == NorthMode.magneticNorth,
            onTap: () => settings.setNorthMode(NorthMode.magneticNorth),
          ),
        ),
      ],
    );
  }

  Widget _toggleButton(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final palette = context.metro;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: selected ? palette.accent : palette.tile,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? palette.onAccent : palette.foreground,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  Widget _buildHeadingReadout(BuildContext context, CompassReading? reading) {
    final scheme = Theme.of(context).colorScheme;
    if (reading == null) {
      return Text(
        'Waiting for the compass…',
        style: TextStyle(fontSize: 17, color: context.metro.muted),
      );
    }
    if (!reading.headingAvailable) {
      return Text(
        'No compass on this device',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w300,
          color: scheme.onSurface,
        ),
      );
    }
    final heading = _displayHeading(reading)!;
    final northLabel =
        settings.northMode == NorthMode.trueNorth ? 'True' : 'Magnetic';
    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${heading.round()}° '),
              TextSpan(
                text: cardinalName(heading),
                style: TextStyle(color: context.metro.accent),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w200),
        ),
        const SizedBox(height: 2),
        Text(
          '$northLabel North'
          '${settings.showMils ? '  •  ${degreesToMils(heading).round()} mils' : ''}',
          style: TextStyle(fontSize: 15, color: scheme.onSurface.withValues(alpha: 0.7)),
        ),
        if (settings.northMode == NorthMode.trueNorth)
          Text(
            'Magnetic: ${reading.magneticHeading!.round()}°  •  '
            'Declination ${reading.declination >= 0 ? '+' : ''}'
            '${reading.declination.toStringAsFixed(1)}°',
            style: TextStyle(fontSize: 13, color: scheme.onSurface.withValues(alpha: 0.6)),
          )
        else
          Text(
            'True: ${reading.trueHeading!.round()}°  •  '
            'Declination ${reading.declination >= 0 ? '+' : ''}'
            '${reading.declination.toStringAsFixed(1)}°',
            style: TextStyle(fontSize: 13, color: scheme.onSurface.withValues(alpha: 0.6)),
          ),
      ],
    );
  }

  Widget _buildCoordinatesCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pos = appState.position;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.place, color: context.metro.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appState.cityName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pos == null
                        ? 'Waiting for location…'
                        : formatLatLon(
                            pos.latitude,
                            pos.longitude,
                            settings.coordFormat,
                          ),
                    style: TextStyle(
                      fontSize: 14,
                      color: scheme.onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh location',
              onPressed: () => appState.refreshLocationAndWeather(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAltitudeCard(BuildContext context) {
    return StreamBuilder<AltitudeState>(
      stream: appState.altitudeService.states,
      builder: (context, snapshot) {
        final state = snapshot.data;
        final altitude = state?.altitudeM;
        final pressure = state?.pressureHpa;
        final altitudeText = altitude == null
            ? '—'
            : settings.useFeet
                ? '${(altitude * 3.28084).round()} ft'
                : '${altitude.round()} m';
        final pressureText =
            pressure == null ? '—' : pressure.toStringAsFixed(1);
        final source = state == null
            ? ''
            : state.hasBarometer
                ? 'Barometer'
                : state.hasGps
                    ? 'GPS'
                    : 'Waiting…';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MetroStatTile(
                    label: 'Altitude',
                    value: altitudeText,
                    accentTile: true,
                    valueFontSize: 36,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MetroStatTile(
                    label: 'Pressure hPa',
                    value: pressureText,
                    valueFontSize: 36,
                  ),
                ),
              ],
            ),
            if (source.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Text(
                      source,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.metro.muted,
                      ),
                    ),
                    if (kIsWeb) ...[
                      const SizedBox(width: 6),
                      const Tooltip(
                        message: 'Web altitude comes from GPS — browsers '
                            'have no barometer.',
                        child: Icon(Icons.info_outline, size: 16),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildNoCompassCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.compass_calibration, color: context.metro.accent),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'This device has no compass sensor, so the needle '
                  'stays hidden. On a phone, hold it flat and move it '
                  'in a figure-8 to wake the sensor up. Coordinates, '
                  'altitude, and weather still work.',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationErrorCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appState.error ?? 'Location unavailable.',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => appState.refreshLocationAndWeather(),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
