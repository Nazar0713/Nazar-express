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
      body: Stack(
        children: [
          FlutterMap(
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
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_on,
                          color: Color(0xFFF36C21), size: 42),
                        Text(
                          'Qarshi',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0B2454),
                            backgroundColor: Colors.white,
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
          Positioned(
            top: 14,
            left: 14,
            right: 14,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(Icons.map_outlined,
                        color: Theme.of(context).colorScheme.primary),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Xizmat xaritasi',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Xarita markazi: Qarshi',
                            style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    const Icon(Icons.my_location_outlined, size: 20),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline,
                      color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Hozircha xaritada Qarshi markazi ko‘rsatiladi. '
                        'Kuryerlarning jonli joylashuvi alohida funksional bosqichda ulanadi.',
                        style: TextStyle(fontSize: 12, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
