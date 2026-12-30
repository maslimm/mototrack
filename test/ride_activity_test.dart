import 'package:flutter_test/flutter_test.dart';
import 'package:mototrack/ride_activity.dart';

void main() {
  test('tracks ride distance, moving time, average speed, and ride type', () {
    final start = DateTime.utc(2026, 12, 26, 10);
    final recorder = RideActivityRecorder()
      ..start(timestamp: start, speedKmh: 0, latitude: -6.2, longitude: 106.8);

    recorder.addPosition(
      timestamp: start.add(const Duration(seconds: 10)),
      latitude: -6.1995,
      longitude: 106.8,
      accuracyMeters: 5,
      speedKmh: 10,
      segmentDistanceMeters: 50,
    );
    recorder.addPosition(
      timestamp: start.add(const Duration(seconds: 20)),
      latitude: -6.199,
      longitude: 106.8,
      accuracyMeters: 5,
      speedKmh: 10,
      segmentDistanceMeters: 50,
    );
    recorder.addPosition(
      timestamp: start.add(const Duration(seconds: 30)),
      latitude: -6.1985,
      longitude: 106.8,
      accuracyMeters: 5,
      speedKmh: 0,
      segmentDistanceMeters: 50,
    );

    final activity = recorder.finish(
      endedAt: start.add(const Duration(seconds: 40)),
      motorcycle: 'Honda Vario 160',
      isTouring: true,
    )!;

    expect(activity.distanceMeters, closeTo(130, 0.01));
    expect(activity.durationSeconds, 40);
    expect(activity.movingSeconds, closeTo(26, 0.01));
    expect(activity.averageSpeedKmh, closeTo(18, 0.01));
    expect(activity.isTouring, isTrue);
    expect(activity.motorcycle, 'Honda Vario 160');
    expect(activity.toShareText(), contains('Kecepatan rata-rata: 18.0 km/j'));
    expect(activity.routePoints, hasLength(4));
    expect(activity.toShareText(), isNot(contains('-6.2')));

    final restored = RideActivity.fromJson(activity.toJson());
    expect(restored.distanceMeters, activity.distanceMeters);
    expect(restored.movingSeconds, activity.movingSeconds);
    expect(restored.isTouring, isTrue);
    expect(restored.routePoints.last.latitude, closeTo(-6.1985, 0.00001));
  });

  test('ignores inaccurate and implausible GPS jumps', () {
    final start = DateTime.utc(2026, 12, 26, 10);
    final recorder = RideActivityRecorder()
      ..start(timestamp: start, speedKmh: 20, latitude: -6.2, longitude: 106.8);

    recorder.addPosition(
      timestamp: start.add(const Duration(seconds: 2)),
      latitude: -6.2,
      longitude: 106.8,
      accuracyMeters: 60,
      speedKmh: 25,
      segmentDistanceMeters: 40,
    );
    recorder.addPosition(
      timestamp: start.add(const Duration(seconds: 4)),
      latitude: -6.199,
      longitude: 106.8,
      accuracyMeters: 5,
      speedKmh: 25,
      segmentDistanceMeters: 120,
    );

    expect(recorder.distanceMeters, 0);
    expect(recorder.movingSeconds, 0);
    expect(recorder.routePoints, hasLength(1));
  });

  test('encoded route preserves positive and negative coordinate deltas', () {
    final points = [
      const RideRoutePoint(latitude: -6.2, longitude: 106.8),
      const RideRoutePoint(latitude: -6.1995, longitude: 106.799),
      const RideRoutePoint(latitude: -6.201, longitude: 106.801),
    ];

    final decoded = decodeRoutePolyline(encodeRoutePolyline(points));

    expect(decoded, hasLength(points.length));
    for (var index = 0; index < points.length; index++) {
      expect(decoded[index].latitude, closeTo(points[index].latitude, 0.00001));
      expect(
        decoded[index].longitude,
        closeTo(points[index].longitude, 0.00001),
      );
    }
  });
}
