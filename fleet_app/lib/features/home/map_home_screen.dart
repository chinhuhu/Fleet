import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../pulse/pulse_screen.dart';

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({super.key});

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen>
    with SingleTickerProviderStateMixin {
  static const String _calgary311Endpoint =
      'https://data.calgary.ca/resource/iahh-g8bj.json';
  static const double _hotspotGridSize = 0.01;
  static const int _hotspotLimit = 40;
  static const int _hotspotRequestLimit = 1200;
  static const Duration _hotspotWindow = Duration(days: 7);
  static const Color _hotspotColor = Color(0xFFFF5A3C);
  static const List<_Hotspot> _fallbackHotspots = [
    _Hotspot(
      position: LatLng(51.0447, -114.0719),
      intensity: 0.85,
      count: 12,
    ),
    _Hotspot(
      position: LatLng(51.0486, -114.0804),
      intensity: 0.75,
      count: 9,
    ),
    _Hotspot(
      position: LatLng(51.0378, -114.0333),
      intensity: 0.7,
      count: 7,
    ),
    _Hotspot(
      position: LatLng(51.0776, -114.1355),
      intensity: 0.8,
      count: 10,
    ),
  ];

  // Controllers & state
  final MapController _mapController = MapController();
  LatLng? _currentPosition;
  bool _isLoadingLocation = true;
  bool _isPulseMode = false;
  late final AnimationController _hotspotPulseController;
  List<_Hotspot> _hotspots = List.of(_fallbackHotspots);

  @override
  void initState() {
    super.initState();
    _determinePosition();
    _loadHotspots();
    _hotspotPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  // Location flow: check service/permission, fetch current position
  Future<void> _determinePosition() async {
    try {
      bool serviceEnabled;
      LocationPermission permission;

      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showError('Location services are disabled.');
        return;
      }

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showError('Location permission denied.');
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _showError('Location permission permanently denied.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      setState(() {
        _currentPosition = LatLng(position.latitude, position.longitude);
        _isLoadingLocation = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_currentPosition != null) {
          _mapController.move(_currentPosition!, 15);
        }
      });

    } catch (e) {
      _showError('Unable to get location: $e');
    }
  }

  Future<void> _loadHotspots() async {
    final uri = _build311Uri();
    try {
      final response = await http.get(uri);
      if (response.statusCode != 200) {
        debugPrint('311 request failed: ${response.statusCode}');
        return;
      }

      final payload = jsonDecode(response.body);
      if (payload is! List) {
        debugPrint('Unexpected 311 response shape.');
        return;
      }

      final cutoff = DateTime.now().subtract(_hotspotWindow);
      final buckets = <String, _HotspotAggregate>{};

      for (final entry in payload) {
        if (entry is! Map) {
          continue;
        }

        final lat = _tryParseDouble(entry['latitude']);
        final lon = _tryParseDouble(entry['longitude']);
        if (lat == null || lon == null) {
          continue;
        }

        final requested = _tryParseDate(entry['requested_date']);
        if (requested != null && requested.isBefore(cutoff)) {
          continue;
        }

        final key = _gridKey(lat, lon, _hotspotGridSize);
        final bucket = buckets.putIfAbsent(key, () => _HotspotAggregate());
        bucket.add(lat, lon);
      }

      if (buckets.isEmpty) {
        return;
      }

      var maxCount = 1;
      for (final bucket in buckets.values) {
        if (bucket.count > maxCount) {
          maxCount = bucket.count;
        }
      }

      final hotspots = buckets.values.map((bucket) {
        final normalized = bucket.count / maxCount;
        final intensity =
            (0.4 + (0.6 * normalized)).clamp(0.4, 1.0).toDouble();
        return _Hotspot(
          position: bucket.center,
          intensity: intensity,
          count: bucket.count,
        );
      }).toList();

      hotspots.sort((a, b) => b.count.compareTo(a.count));
      final next = hotspots.take(_hotspotLimit).toList();

      if (!mounted) {
        return;
      }

      setState(() => _hotspots = next);
    } catch (e) {
      debugPrint('Failed to load 311 hotspots: $e');
    }
  }

  // Error helper
  void _showError(String message) {
    setState(() => _isLoadingLocation = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Uri _build311Uri() {
    final query = <String, String>{
      r'$select': 'requested_date,latitude,longitude',
      r'$where': "location_type='Service Request Location' "
          'AND latitude IS NOT NULL AND longitude IS NOT NULL',
      r'$order': 'requested_date DESC',
      r'$limit': _hotspotRequestLimit.toString(),
    };

    return Uri.parse(_calgary311Endpoint).replace(queryParameters: query);
  }

  double? _tryParseDouble(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value.toString());
  }

  DateTime? _tryParseDate(Object? value) {
    if (value == null) {
      return null;
    }
    return DateTime.tryParse(value.toString());
  }

  String _gridKey(double lat, double lon, double gridSize) {
    final latKey = (lat / gridSize).floorToDouble() * gridSize;
    final lonKey = (lon / gridSize).floorToDouble() * gridSize;
    return '${latKey.toStringAsFixed(3)}|${lonKey.toStringAsFixed(3)}';
  }

  void _zoomIn() {
    final camera = _mapController.camera;
    _mapController.move(camera.center, camera.zoom + 1);
  }

  void _zoomOut() {
    final camera = _mapController.camera;
    _mapController.move(camera.center, camera.zoom - 1);
  }

  @override
  void dispose() {
    _hotspotPulseController.dispose();
    super.dispose();
  }

  List<CircleMarker> _buildHotspotCircles(double t) {
    final pulse = (1 - math.cos(2 * math.pi * t)) / 2;
    return _hotspots.expand((hotspot) {
      final intensity = hotspot.intensity.clamp(0.4, 1.0).toDouble();
      final coreRadius = 6 + (6 * intensity);
      final midRadius = coreRadius + 14 + (16 * pulse * intensity);
      final glowRadius = coreRadius + 30 + (22 * pulse * intensity);

      final coreAlpha = 0.6 + (0.3 * intensity);
      final midAlpha = (0.16 + (0.22 * pulse)) * intensity;
      final glowAlpha = 0.06 * intensity;

      return [
        CircleMarker(
          point: hotspot.position,
          radius: glowRadius,
          color: _hotspotColor.withValues(alpha: glowAlpha),
        ),
        CircleMarker(
          point: hotspot.position,
          radius: midRadius,
          color: _hotspotColor.withValues(alpha: midAlpha),
        ),
        CircleMarker(
          point: hotspot.position,
          radius: coreRadius,
          color: _hotspotColor.withValues(alpha: coreAlpha),
        ),
      ];
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Map + live location
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter:
                  _currentPosition ?? const LatLng(51.0447, -114.0719),
              initialZoom: _currentPosition != null ? 15 : 12,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.fleet_app',
              ),
              AnimatedBuilder(
                animation: _hotspotPulseController,
                builder: (context, child) {
                  return CircleLayer(
                    circles: _buildHotspotCircles(
                      _hotspotPulseController.value,
                    ),
                  );
                },
              ),
              CurrentLocationLayer(
                alignPositionOnUpdate: AlignOnUpdate.never,
              ),
            ],
          ),

          // Pulse switch (slide up for Pulse, down for Map)
          Positioned(
            left: 16,
            top: MediaQuery.of(context).size.height * 0.40,
            child: GestureDetector(
              onTap: () {
                setState(() => _isPulseMode = !_isPulseMode);
                if (_isPulseMode) {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => const PulseScreen(),
                        ),
                      )
                      .then((_) {
                    if (mounted) {
                      setState(() => _isPulseMode = false);
                    }
                  });
                }
              },
              child: Container(
                width: 56,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(28),
                  
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    alignment: _isPulseMode
                        ? Alignment.topCenter
                        : Alignment.bottomCenter,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.blue,
                      ),
                      child: Icon(
                        _isPulseMode ? Icons.play_arrow : Icons.map,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Zoom controls
          Positioned(
            right: 16,
            bottom: 120,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: 'zoomIn',
                  mini: true,
                  onPressed: _zoomIn,
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 12),
                FloatingActionButton(
                  heroTag: 'zoomOut',
                  mini: true,
                  onPressed: _zoomOut,
                  child: const Icon(Icons.remove),
                ),
              ],
            ),
          ),

          // Bottom search bar overlay
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(24),
              color: Colors.white,
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search location or news',
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),

          // Loading overlay
          if (_isLoadingLocation)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}

class _Hotspot {
  final LatLng position;
  final double intensity;
  final int count;

  const _Hotspot({
    required this.position,
    required this.intensity,
    this.count = 1,
  });
}

class _HotspotAggregate {
  int count = 0;
  double sumLat = 0;
  double sumLon = 0;

  void add(double lat, double lon) {
    sumLat += lat;
    sumLon += lon;
    count += 1;
  }

  LatLng get center {
    if (count == 0) {
      return const LatLng(51.0447, -114.0719);
    }
    return LatLng(sumLat / count, sumLon / count);
  }
}
