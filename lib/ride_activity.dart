import 'dart:math' as math;

class RideActivityRecorder {
  static const minimumMovingSpeedKmh = 2.0;
  static const maximumAcceptedSegmentMeters = 80.0;
  static const minimumMovingSegmentMeters = 0.15;

  DateTime? startedAt;
  DateTime? _lastTimestamp;
  double? _lastSpeedKmh;
  final List<RideRoutePoint> routePoints = [];
  double distanceMeters = 0;
  double movingSeconds = 0;
  double maxSpeedKmh = 0;

  bool get isStarted => startedAt != null;

  void start({
    required DateTime timestamp,
    required double speedKmh,
    required double latitude,
    required double longitude,
  }) {
    startedAt = timestamp;
    _lastTimestamp = timestamp;
    _lastSpeedKmh = speedKmh;
    distanceMeters = 0;
    movingSeconds = 0;
    maxSpeedKmh = math.max(0, speedKmh);
    routePoints
      ..clear()
      ..add(RideRoutePoint(latitude: latitude, longitude: longitude));
  }

  void addPosition({
    required DateTime timestamp,
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required double speedKmh,
    required double segmentDistanceMeters,
  }) {
    final previousTimestamp = _lastTimestamp;
    final previousSpeed = _lastSpeedKmh;
    if (previousTimestamp == null || previousSpeed == null) return;

    final elapsedSeconds =
        timestamp.difference(previousTimestamp).inMicroseconds / 1000000;
    if (!elapsedSeconds.isFinite || elapsedSeconds <= 0) return;
    if (accuracyMeters > 25) {
      _rebase(timestamp, speedKmh);
      return;
    }

    if (elapsedSeconds > 15 ||
        !segmentDistanceMeters.isFinite ||
        segmentDistanceMeters < 0 ||
        segmentDistanceMeters > maximumAcceptedSegmentMeters) {
      _rebase(timestamp, speedKmh);
      return;
    }

    final movingFraction = _movingFraction(previousSpeed, speedKmh);
    final movingDistance = segmentDistanceMeters * movingFraction;
    if (movingDistance >= minimumMovingSegmentMeters) {
      distanceMeters += movingDistance;
      movingSeconds += elapsedSeconds * movingFraction;
    }
    if (movingFraction > 0 &&
        segmentDistanceMeters >= 3 &&
        routePoints.length < 50000) {
      routePoints.add(RideRoutePoint(latitude: latitude, longitude: longitude));
    }
    if (speedKmh.isFinite && speedKmh >= 0) {
      maxSpeedKmh = math.max(maxSpeedKmh, speedKmh);
    }
    _rebase(timestamp, speedKmh);
  }

  RideActivity? finish({
    required DateTime endedAt,
    required String motorcycle,
    required bool isTouring,
  }) {
    final start = startedAt;
    if (start == null) return null;
    final durationSeconds = math.max(
      0.0,
      endedAt.difference(start).inMicroseconds / 1000000,
    );
    return RideActivity(
      startedAt: start,
      endedAt: endedAt,
      motorcycle: motorcycle,
      isTouring: isTouring,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      movingSeconds: movingSeconds,
      averageSpeedKmh: movingSeconds <= 0
          ? 0
          : distanceMeters / movingSeconds * 3.6,
      maxSpeedKmh: maxSpeedKmh,
      routePolyline: encodeRoutePolyline(routePoints),
    );
  }

  void _rebase(DateTime timestamp, double speedKmh) {
    _lastTimestamp = timestamp;
    _lastSpeedKmh = speedKmh.isFinite ? math.max(0, speedKmh) : 0;
  }

  double _movingFraction(double previousSpeed, double nextSpeed) {
    final previousMoving = previousSpeed >= minimumMovingSpeedKmh;
    final nextMoving = nextSpeed >= minimumMovingSpeedKmh;
    if (previousMoving && nextMoving) return 1;
    if (!previousMoving && !nextMoving) return 0;

    final speedChange = nextSpeed - previousSpeed;
    if (speedChange == 0) return 0;
    final crossingFraction =
        ((minimumMovingSpeedKmh - previousSpeed) / speedChange).clamp(0.0, 1.0);
    return previousMoving ? crossingFraction : 1 - crossingFraction;
  }
}

class RideActivity {
  const RideActivity({
    required this.startedAt,
    required this.endedAt,
    required this.motorcycle,
    required this.isTouring,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.movingSeconds,
    required this.averageSpeedKmh,
    required this.maxSpeedKmh,
    this.routePolyline = '',
  });

  final DateTime startedAt;
  final DateTime endedAt;
  final String motorcycle;
  final bool isTouring;
  final double distanceMeters;
  final double durationSeconds;
  final double movingSeconds;
  final double averageSpeedKmh;
  final double maxSpeedKmh;
  final String routePolyline;
  List<RideRoutePoint> get routePoints => decodeRoutePolyline(routePolyline);

  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'motorcycle': motorcycle,
    'isTouring': isTouring,
    'distanceMeters': distanceMeters,
    'durationSeconds': durationSeconds,
    'movingSeconds': movingSeconds,
    'averageSpeedKmh': averageSpeedKmh,
    'maxSpeedKmh': maxSpeedKmh,
    'routePolyline': routePolyline,
  };

  factory RideActivity.fromJson(Map<String, dynamic> json) => RideActivity(
    startedAt: DateTime.parse(json['startedAt'] as String),
    endedAt: DateTime.parse(json['endedAt'] as String),
    motorcycle: json['motorcycle'] as String? ?? 'Motor saya',
    isTouring: json['isTouring'] as bool? ?? false,
    distanceMeters: (json['distanceMeters'] as num).toDouble(),
    durationSeconds: (json['durationSeconds'] as num).toDouble(),
    movingSeconds: (json['movingSeconds'] as num?)?.toDouble() ?? 0,
    averageSpeedKmh: (json['averageSpeedKmh'] as num).toDouble(),
    maxSpeedKmh: (json['maxSpeedKmh'] as num?)?.toDouble() ?? 0,
    routePolyline: json['routePolyline'] as String? ?? '',
  );

  String toShareText() => [
    'MotoTrack — ${isTouring ? 'Touring' : 'Perjalanan'}',
    'Motor: $motorcycle',
    'Jarak: ${(distanceMeters / 1000).toStringAsFixed(2)} km',
    'Durasi: ${formatRideDuration(durationSeconds)}',
    'Waktu bergerak: ${formatRideDuration(movingSeconds)}',
    'Kecepatan rata-rata: ${averageSpeedKmh.toStringAsFixed(1)} km/j',
    'Kecepatan maksimum: ${maxSpeedKmh.toStringAsFixed(1)} km/j',
    'Mulai: ${formatRideDate(startedAt)}',
  ].join('\n');
}

class RideRoutePoint {
  const RideRoutePoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

String encodeRoutePolyline(List<RideRoutePoint> points) {
  var previousLatitude = 0;
  var previousLongitude = 0;
  final encoded = StringBuffer();

  for (final point in points) {
    final latitude = (point.latitude * 1e5).round();
    final longitude = (point.longitude * 1e5).round();
    _encodePolylineValue(latitude - previousLatitude, encoded);
    _encodePolylineValue(longitude - previousLongitude, encoded);
    previousLatitude = latitude;
    previousLongitude = longitude;
  }
  return encoded.toString();
}

List<RideRoutePoint> decodeRoutePolyline(String encoded) {
  final points = <RideRoutePoint>[];
  var latitude = 0;
  var longitude = 0;
  var index = 0;

  while (index < encoded.length) {
    final decodedLatitude = _decodePolylineValue(encoded, index);
    latitude += decodedLatitude.value;
    index = decodedLatitude.nextIndex;
    if (index >= encoded.length) {
      throw const FormatException('Polyline rute tidak lengkap.');
    }
    final decodedLongitude = _decodePolylineValue(encoded, index);
    longitude += decodedLongitude.value;
    index = decodedLongitude.nextIndex;
    points.add(
      RideRoutePoint(latitude: latitude / 1e5, longitude: longitude / 1e5),
    );
  }
  return points;
}

void _encodePolylineValue(int value, StringBuffer output) {
  var encoded = value < 0 ? ~(value << 1) : value << 1;
  while (encoded >= 0x20) {
    output.writeCharCode((0x20 | (encoded & 0x1f)) + 63);
    encoded >>= 5;
  }
  output.writeCharCode(encoded + 63);
}

({int value, int nextIndex}) _decodePolylineValue(
  String encoded,
  int startIndex,
) {
  var result = 0;
  var shift = 0;
  var index = startIndex;
  while (index < encoded.length) {
    final value = encoded.codeUnitAt(index++) - 63;
    if (value < 0 || value > 0x3f || shift > 30) {
      throw const FormatException('Polyline rute tidak valid.');
    }
    result |= (value & 0x1f) << shift;
    shift += 5;
    if (value < 0x20) {
      return (
        value: result & 1 == 1 ? ~(result >> 1) : result >> 1,
        nextIndex: index,
      );
    }
  }
  throw const FormatException('Polyline rute tidak lengkap.');
}

String formatRideDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/'
      '${local.year} ${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String formatRideDuration(double seconds) {
  final duration = Duration(seconds: seconds.round());
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final remainderSeconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${remainderSeconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainderSeconds.toString().padLeft(2, '0')}';
}
