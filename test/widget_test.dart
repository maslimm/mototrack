import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:mototrack/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ride screen shows motor, touring mode, and GPS start', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MotoTrackApp());
    await tester.pumpAndSettle();

    expect(find.text('MOTOTRACK'), findsOneWidget);
    expect(find.text('MOTOR SAYA'), findsOneWidget);
    expect(find.text('Tandai jika sedang touring'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('AKTIFKAN GPS'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('AKTIFKAN GPS'), 300);
    expect(find.text('AKTIFKAN GPS'), findsOneWidget);

    await tester.tap(find.text('Aktivitas'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada perjalanan'), findsOneWidget);
  });

  testWidgets('saved ride shows its motorcycle and share action', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'mototrack_motorcycle_v1': 'Honda Vario 160',
      'mototrack_activities_v1': jsonEncode([
        {
          'startedAt': '2026-12-26T10:00:00.000Z',
          'endedAt': '2026-12-26T11:00:00.000Z',
          'motorcycle': 'Honda Vario 160',
          'isTouring': true,
          'distanceMeters': 42500.0,
          'durationSeconds': 3600.0,
          'movingSeconds': 3000.0,
          'averageSpeedKmh': 51.0,
          'maxSpeedKmh': 92.0,
        },
      ]),
    });

    await tester.pumpWidget(const MotoTrackApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktivitas'));
    await tester.pumpAndSettle();

    expect(find.text('Honda Vario 160'), findsOneWidget);
    expect(find.textContaining('TOURING'), findsOneWidget);
    expect(find.text('42.50 km'), findsOneWidget);
    expect(find.text('01:00:00'), findsOneWidget);
    expect(find.text('51.0 km/j'), findsOneWidget);
    expect(find.text('BAGIKAN GAMBAR'), findsOneWidget);
    await tester.tap(find.text('BAGIKAN GAMBAR'));
    await tester.pumpAndSettle();
    expect(find.text('BAGIKAN AKTIVITAS'), findsOneWidget);
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('SIMPAN GAMBAR'), findsOneWidget);
    expect(find.text('AVG SPEED'), findsOneWidget);
  });
}
