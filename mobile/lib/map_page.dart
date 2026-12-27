import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// OpenStreetMap view for Nazar Express.
/// Initial view is centered on Qarshi; live GPS tracking will be added separately.
class MapPage extends StatelessWidget {
  const MapPage({super.key});

  static const LatLng _qarshi = LatLng(38.8610, 65.7890);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nazar Express xaritasi'),
      ),
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: _qarshi,
          initialZoom: 12,
          minZoom: 4,
          maxZoom: 18,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.nazar_express_mobile',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: _qarshi,
                width: 52,
                height: 58,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_on,
                      color: Theme.of(context).colorScheme.primary,
                      size: 42,
                    ),
                    Text(
                      'Qarshi',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          RichAttributionWidget(
            attributions: [
              TextSourceAttribution('© OpenStreetMap contributors'),
            ],
          ),
        ],
      ),
    );
  }
}
