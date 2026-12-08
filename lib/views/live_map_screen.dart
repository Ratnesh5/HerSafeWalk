import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/safe_place.dart';
import '../providers/safety_provider.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final MapController _mapController = MapController();

  void _showSafePlaceSheet(BuildContext context, SafePlace place) {
    final isPolice = place.category == SafePlaceCategory.police;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isPolice
                      ? const Color(0xFF1D4ED8).withValues(alpha: 0.12)
                      : const Color(0xFFD92D58).withValues(alpha: 0.12),
                  child: Icon(
                    isPolice ? Icons.local_police : Icons.local_hospital,
                    color: isPolice
                        ? const Color(0xFF1D4ED8)
                        : const Color(0xFFD92D58),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${place.category.label} • ${place.formattedDistance} away',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final uri = Uri.parse(
                    'https://www.google.com/maps/dir/?api=1&destination=${place.latitude},${place.longitude}',
                  );
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                icon: const Icon(Icons.directions),
                label: const Text('Navigate in Maps'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();
    final loc = provider.currentLocation;
    final center = loc != null
        ? LatLng(loc.latitude, loc.longitude)
        : const LatLng(28.6139, 77.2090);

    final polylinePoints = provider.routePoints
        .map((p) => LatLng(p.latitude, p.longitude))
        .toList();

    final safePlaceMarkers = provider.showSafePlaces
        ? provider.safePlaces.map((place) {
            final isPolice = place.category == SafePlaceCategory.police;
            final color =
                isPolice ? const Color(0xFF1D4ED8) : const Color(0xFFD92D58);
            return Marker(
              point: LatLng(place.latitude, place.longitude),
              width: 38,
              height: 38,
              child: GestureDetector(
                onTap: () => _showSafePlaceSheet(context, place),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: color, width: 2),
                    boxShadow: const [
                      BoxShadow(blurRadius: 4, color: Colors.black26),
                    ],
                  ),
                  child: Icon(
                    isPolice ? Icons.local_police : Icons.local_hospital,
                    color: color,
                    size: 20,
                  ),
                ),
              ),
            );
          }).toList()
        : <Marker>[];

    final shareLink = provider.liveTrackingShareUrl ?? loc?.googleMapsUrl;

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
            MarkerLayer(
              markers: [
                ...safePlaceMarkers,
                if (loc != null)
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
          top: 12,
          right: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FilledButton.tonalIcon(
                onPressed: provider.toggleSafePlaces,
                icon: Icon(
                  provider.showSafePlaces
                      ? Icons.local_police
                      : Icons.local_police_outlined,
                ),
                label: Text(
                  provider.showSafePlaces
                      ? 'Safe Places (${provider.safePlaces.length})'
                      : 'Safe Places Off',
                ),
              ),
              const SizedBox(height: 6),
              if (provider.showSafePlaces)
                FloatingActionButton.small(
                  heroTag: 'refresh_safe_places',
                  tooltip: 'Refresh nearby police & hospitals',
                  onPressed: provider.isLoadingSafePlaces
                      ? null
                      : provider.loadNearbySafePlaces,
                  child: provider.isLoadingSafePlaces
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                ),
            ],
          ),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          loc != null
                              ? '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}'
                              : 'Waiting for GPS fix...',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: provider.cloudSynced
                              ? const Color(0xFF0F9D8A).withValues(alpha: 0.14)
                              : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          provider.cloudSynced
                              ? 'Cloud Synced'
                              : (provider.firebaseDbUrl.isEmpty
                                  ? 'Local GPS'
                                  : 'Offline Fallback'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: provider.cloudSynced
                                ? const Color(0xFF0F9D8A)
                                : Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (loc?.address != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      loc!.address!,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (provider.safePlacesStatusNote != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      provider.safePlacesStatusNote!,
                      style:
                          const TextStyle(fontSize: 11, color: Colors.black45),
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
                        tooltip: provider.liveTrackingShareUrl != null
                            ? 'Copy Live Tracking Link'
                            : 'Copy Google Maps Link',
                        onPressed: shareLink == null
                            ? null
                            : () {
                                Clipboard.setData(
                                  ClipboardData(text: shareLink),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      provider.liveTrackingShareUrl != null
                                          ? 'Live tracking link copied!'
                                          : 'Location link copied!',
                                    ),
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
