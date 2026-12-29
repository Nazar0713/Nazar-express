import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Order-scoped GPS helper. Start only after a courier accepts an order.
/// Stop the stream on completion, cancellation, logout, or loss of assignment.
class CourierGpsService {
  CourierGpsService(this._client);
  final SupabaseClient _client;
  StreamSubscription<Position>? _subscription;
  String? _activeOrderId;

  Future<void> start(String orderId) async {
    await stop();
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Telefon joylashuv xizmati o‘chiq.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('GPS ruxsati berilmadi.');
    }
    _activeOrderId = orderId;
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 25,
    );
    _subscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen((position) async {
      final currentOrder = _activeOrderId;
      if (currentOrder == null) return;
      try {
        await _client.rpc('update_my_courier_location', params: {
          'p_order_id': currentOrder,
          'p_latitude': position.latitude,
          'p_longitude': position.longitude,
          'p_accuracy_m': position.accuracy,
        });
      } catch (_) {
        // Keep the stream alive; the next position can retry.
      }
    });
  }

  Future<void> stop() async {
    _activeOrderId = null;
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> dispose() => stop();
}
