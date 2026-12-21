import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Raised when a position cannot be obtained; [message] is user-facing.
class LocationUnavailableException implements Exception {
  LocationUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Thin wrapper over geolocator for the teacher check-in flow. The decision
/// whether the position is inside the geofence is made on the server
/// (`mark_teacher_present`), never here.
class GeofenceService {
  /// Continuous position updates for automatic check-in. Asks for location
  /// permission once, then emits a fix whenever the phone moves ~20 m. On
  /// Android a small foreground notification keeps it alive in the background.
  Stream<Position> watchPositions() async* {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationUnavailableException(
        'Location is turned off. Enable GPS so attendance can be marked automatically.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw LocationUnavailableException(
        'Location permission is needed to mark attendance automatically. '
        'Enable it in the phone Settings.',
      );
    }
    final LocationSettings settings =
        defaultTargetPlatform == TargetPlatform.android
            ? AndroidSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 20,
                intervalDuration: const Duration(seconds: 30),
                foregroundNotificationConfig: const ForegroundNotificationConfig(
                  notificationTitle: 'Vidyavardhini Classes',
                  notificationText:
                      'Attendance will be marked when you reach the institute',
                  notificationChannelName: 'Attendance',
                  enableWakeLock: true,
                ),
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 20,
              );
    yield* Geolocator.getPositionStream(locationSettings: settings);
  }

  /// Current position. With [promptForPermission] false (silent auto
  /// check-in) it returns null instead of asking when permission is missing.
  Future<Position?> currentPosition({bool promptForPermission = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!promptForPermission) return null;
      throw LocationUnavailableException(
        'Location is turned off. Enable GPS and try again.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && promptForPermission) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (!promptForPermission) return null;
      throw LocationUnavailableException(
        permission == LocationPermission.deniedForever
            ? 'Location permission is blocked. Enable it in the phone Settings.'
            : 'Location permission is required to check in.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
    } on TimeoutException {
      throw LocationUnavailableException(
        'Could not get your location in time. Go outside or near a window and try again.',
      );
    }
  }
}
