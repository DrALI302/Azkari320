import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../services/prayer_service.dart';

/// Qibla direction. The bearing to the Kaaba is pure maths and is shown as a
/// number, so the screen is useful even on a phone with no compass sensor; when
/// there is one, the needle turns with the device.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  static const _kaabaLat = 21.4224779;
  static const _kaabaLon = 39.8251832;

  static const _compass = EventChannel('azkari/compass');

  StreamSubscription<dynamic>? _headingSub;
  double? _heading;
  double? _bearing;
  double? _latitude;
  double? _longitude;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLocation();
    _listenCompass();
  }

  @override
  void dispose() {
    _headingSub?.cancel();
    super.dispose();
  }

  void _listenCompass() {
    try {
      _headingSub = _compass.receiveBroadcastStream().listen(
        (event) {
          final value = (event as num).toDouble();
          if (mounted) setState(() => _heading = value);
        },
        onError: (_) {
          if (mounted) setState(() => _heading = null);
        },
        cancelOnError: false,
      );
    } catch (_) {
      // No compass on this device; the numeric bearing still works.
    }
  }

  Future<void> _loadLocation() async {
    try {
      final settings = await PrayerService.instance.load();
      var lat = settings.latitude;
      var lon = settings.longitude;
      var located = true;

      // A fresh fix when the phone allows it, otherwise the city saved in the
      // prayer settings, and the screen says which one it used.
      final position = await _currentPosition();
      if (position != null) {
        lat = position.latitude;
        lon = position.longitude;
      } else {
        located = false;
      }

      if (!mounted) return;
      setState(() {
        _latitude = lat;
        _longitude = lon;
        _bearing = _qiblaBearing(lat, lon);
        _loading = false;
        if (!located) {
          _error = L.pick(
              'مقدرناش ناخد موقعك الحالي، فالاتجاه محسوب على «${settings.cityName}» (${lat.toStringAsFixed(3)}, ${lon.toStringAsFixed(3)}). حدّث الموقع من إعدادات المواقيت لو مش مكانك.',
              'Could not get your current location, so the direction is worked out for "${settings.cityName}" (${lat.toStringAsFixed(3)}, ${lon.toStringAsFixed(3)}). Update the location from the prayer time settings if that is not where you are.');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '${L.pick('تعذر حساب الاتجاه', "Could not work out the direction")}: $e';
      });
    }
  }

  Future<Position?> _currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 15),
          // The platform location manager, not the Google Play services one:
          // Huawei phones have no Play services and would otherwise never get
          // a fix.
          forceLocationManager: true,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Initial great-circle bearing from the user to the Kaaba, in degrees from
  /// true north, clockwise.
  static double _qiblaBearing(double lat, double lon) {
    final phi1 = lat * math.pi / 180;
    final phi2 = _kaabaLat * math.pi / 180;
    final dLon = (_kaabaLon - lon) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bearing = _bearing;
    final heading = _heading;

    // How far the phone is turned away from the qibla.
    final diff = (bearing != null && heading != null)
        ? _normalise(bearing - heading)
        : null;
    final aligned = diff != null && diff.abs() <= 5;

    return Scaffold(
      appBar: AppBar(title: Text(L.pick('اتجاه القبلة', "Qibla direction"))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                if (bearing != null) ...[
                  Center(
                    child: SizedBox(
                      width: 280,
                      height: 280,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.primaryContainer
                                  .withValues(alpha: aligned ? 0.65 : 0.25),
                              border: Border.all(
                                color: aligned
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                                width: aligned ? 3 : 1,
                              ),
                            ),
                          ),
                          // The dial is fixed to the screen and the needle
                          // shows the qibla relative to where the phone points:
                          // at zero difference it points straight up.
                          _Dial(scheme: scheme),
                          Transform.rotate(
                            angle: ((bearing - (heading ?? 0)) * math.pi) / 180,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.navigation_rounded,
                                    size: 54, color: scheme.primary),
                                const SizedBox(height: 60),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      '${bearing.toStringAsFixed(0)}° ${L.pick('من الشمال', 'from north')}',
                      style: GoogleFonts.cairo(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      heading == null
                          ? L.pick('الجهاز مابيبعتش قراءة بوصلة، فاستخدم الرقم ده مع بوصلة أو خرائط', "The device sends no compass reading, so use this number with a compass or a map")
                          : aligned
                              ? L.pick('أنت في اتجاه القبلة ✅', "You are facing the qibla ✅")
                              : 'لفّ الجهاز ${diff! > 0 ? L.pick('يمين', "right") : L.pick('شمال', "left")} '
                                  '${diff.abs().toStringAsFixed(0)}°',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        color: aligned ? scheme.primary : scheme.onSurface,
                        fontWeight:
                            aligned ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (heading != null)
                    Center(
                      child: Text(
                        '${L.pick('اتجاه الجهاز الآن', 'Device heading now')}: ${heading.toStringAsFixed(0)}°',
                        style: GoogleFonts.cairo(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      '${L.pick('الموقع', 'Location')}: ${_latitude?.toStringAsFixed(3)}, '
                      '${_longitude?.toStringAsFixed(3)}',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _error!,
                        style: GoogleFonts.cairo(fontSize: 13, height: 1.7),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      L.pick(
                          'الاتجاه محسوب على المسافة الأقصر لكعبة مكة (21.4225° شمال، 39.8252° شرق). لو البوصلة بتتحرك غلط، حرّك الجهاز على شكل رقم ٨ دقيقة عشان الحساس يتظبط، وابعد عن أي حديد أو مغناطيس قريب.',
                          'The direction is the shortest distance to the Kaaba in Makkah (21.4225° N, 39.8252° E). If the compass moves wrongly, move the device in a figure of eight for a minute so the sensor settles, and keep away from nearby iron or magnets.'),
                      style: GoogleFonts.cairo(fontSize: 12.5, height: 1.75),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  static double _normalise(double degrees) {
    var d = degrees % 360;
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    return d;
  }
}

class _Dial extends StatelessWidget {
  final ColorScheme scheme;

  const _Dial({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        for (var i = 0; i < 12; i++)
          Transform.rotate(
            angle: (i * 30) * math.pi / 180,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: i % 3 == 0 ? 4 : 2,
                height: i % 3 == 0 ? 16 : 9,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Text(
              L.pick('ش', "N"),
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
