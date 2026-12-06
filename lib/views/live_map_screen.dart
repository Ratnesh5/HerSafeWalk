import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../providers/safety_provider.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();
    final loc = provider.currentLocation;
    final center = loc != null
        ? LatLng(loc.latitude, loc.longitude)
        : const LatLng(28.6139, 77.2090); // Default fallback: New Delhi

    final polylinePoints = provider.routePoints
        .map((p) => LatLng(p.latitude, p.longitude))
        .toList();

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 15.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.hersafewalk.app',
            ),
            if (polylinePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: polylinePoints,
                    strokeWidth: 4.5,
                    color: const Color(0xFF0F9D8A),
                  ),
                ],
              ),
            if (loc != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: center,
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFD92D58).withValues(alpha: 0.2),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.my_location,
                          color: Color(0xFFD92D58),
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc != null
                        ? '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}'
                        : 'Waiting for GPS fix...',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (loc?.address != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      loc!.address!,
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: provider.isTracking
                                ? const Color(0xFFD92D58)
                                : const Color(0xFF0F9D8A),
                          ),
                          onPressed: provider.toggleLiveTracking,
                          icon: Icon(
                            provider.isTracking ? Icons.stop : Icons.play_arrow,
                          ),
                          label: Text(
                            provider.isTracking
                                ? 'Stop Tracking'
                                : 'Start Live Walk',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Center on current location',
                        onPressed: () async {
                          await provider.refreshCurrentLocation();
                          final updated = provider.currentLocation;
                          if (updated != null) {
                            _mapController.move(
                              LatLng(updated.latitude, updated.longitude),
                              16,
                            );
                          }
                        },
                        icon: const Icon(Icons.gps_fixed),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filledTonal(
                        tooltip: 'Copy Google Maps Link',
                        onPressed: loc == null
                            ? null
                            : () {
                                Clipboard.setData(
                                  ClipboardData(text: loc.googleMapsUrl),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Location link copied!'),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.copy),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
