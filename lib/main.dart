import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mototrack/activity_share_page.dart';
import 'package:latlong2/latlong.dart' as map_math;
import 'package:material_ui/material_ui.dart';
import 'package:mototrack/ride_activity.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _background = Color(0xFF090E1B);
const _surface = Color(0xDB19283D);
const _surfaceRaised = Color(0xE6203048);
const _outline = Color(0x5877C4E0);
const _accent = Color(0xFF7DE6FF);
const _glassViolet = Color(0xFFB6A5FF);
const _muted = Color(0xFF9BAEC4);

void main() {
  runApp(const MotoTrackApp());
}

class MotoTrackApp extends StatelessWidget {
  const MotoTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MotoTrack',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: const ColorScheme.dark(
          primary: _accent,
          secondary: _glassViolet,
          onPrimary: Color(0xFF08111D),
          surface: _surface,
          onSurface: Color(0xFFF4F6F8),
          error: Color(0xFFFF6B6B),
        ),
        dividerColor: _outline,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _surfaceRaised,
        ),
      ),
      home: const MotoTrackHome(),
    );
  }
}

class MotoTrackHome extends StatefulWidget {
  const MotoTrackHome({super.key});

  @override
  State<MotoTrackHome> createState() => _MotoTrackHomeState();
}

class _MotoTrackHomeState extends State<MotoTrackHome> {
  static const _historyKey = 'mototrack_activities_v1';
  static const _motorcycleKey = 'mototrack_motorcycle_v1';
  static const _maxAcceptedAccuracyMeters = 25.0;

  final RideActivityRecorder _recorder = RideActivityRecorder();
  final List<RideActivity> _activities = [];
  StreamSubscription<Position>? _positionSubscription;
  Timer? _gpsSearchTimer;
  Timer? _displayTimer;
  Position? _position;
  Position? _lastRidePosition;
  String _motorcycle = 'Motor saya';
  String? _gpsError;
  int _selectedTab = 0;
  bool _isListening = false;
  bool _isRecording = false;
  bool _isTouring = true;
  bool _gpsSearchTimedOut = false;
  double _displayElapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  @override
  void dispose() {
    _gpsSearchTimer?.cancel();
    _displayTimer?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    final preferences = await SharedPreferences.getInstance();
    final motorcycle = preferences.getString(_motorcycleKey);
    final storedActivities = preferences.getString(_historyKey);
    if (motorcycle != null && motorcycle.trim().isNotEmpty) {
      _motorcycle = motorcycle;
    }
    if (storedActivities != null) {
      try {
        final decoded = jsonDecode(storedActivities) as List<dynamic>;
        _activities.addAll(
          decoded.map(
            (item) => RideActivity.fromJson(item as Map<String, dynamic>),
          ),
        );
      } on FormatException catch (error) {
        _showMessage('Riwayat perjalanan tidak bisa dibaca: ${error.message}');
      } on TypeError catch (error) {
        _showMessage('Format riwayat tidak valid: $error');
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _enableGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() {
          _isListening = false;
          _position = null;
          _gpsError = 'Aktifkan layanan lokasi untuk merekam perjalanan.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        setState(
          () => _gpsError = 'Izin lokasi belum diberikan. Izinkan lokasi untuk merekam perjalanan.',
        );
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        setState(
          () => _gpsError = 'Izin lokasi ditolak permanen. Ubah izin MotoTrack di Pengaturan Android.',
        );
        return;
      }

      await _positionSubscription?.cancel();
      _gpsSearchTimer?.cancel();
      setState(() {
        _gpsError = null;
        _isListening = true;
        _gpsSearchTimedOut = false;
      });

      final settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(milliseconds: 1000),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'MotoTrack GPS aktif',
          notificationText: 'Lokasi digunakan untuk perjalanan motor.',
          notificationChannelName: 'Rekaman perjalanan',
          setOngoing: true,
          enableWakeLock: true,
        ),
      );
      _positionSubscription =
          Geolocator.getPositionStream(locationSettings: settings).listen(
            _onPosition,
            onError: (Object error) {
              if (!mounted) return;
              _gpsSearchTimer?.cancel();
              _displayTimer?.cancel();
              setState(() {
                _isListening = false;
                _position = null;
                _isRecording = false;
                _lastRidePosition = null;
                _gpsError = 'Pembaruan GPS gagal: $error';
                _gpsSearchTimedOut = false;
              });
              _showMessage(
                'GPS terputus. Perjalanan dihentikan agar hasil tidak keliru.',
              );
              unawaited(_finishRide());
            },
          );
      _gpsSearchTimer = Timer(const Duration(seconds: 30), () {
        if (!mounted || !_isListening) return;
        final position = _position;
        final hasFreshPosition =
            position != null &&
            DateTime.now().difference(position.timestamp) <
                const Duration(seconds: 5);
        if (hasFreshPosition) return;
        setState(() {
          _gpsSearchTimedOut = true;
          _gpsError = 'Belum mendapat posisi GPS. Pindah ke area terbuka, lalu coba lagi.';
        });
      });
    } catch (error) {
      _gpsSearchTimer?.cancel();
      if (mounted) {
        setState(() {
          _isListening = false;
          _gpsSearchTimedOut = false;
          _gpsError = 'Tidak dapat memulai GPS: $error';
        });
      }
    }
  }

  void _onPosition(Position position) {
    _gpsSearchTimer?.cancel();
    final previous = _position;
    _position = position;
    _gpsSearchTimedOut = false;
    _gpsError = null;

    if (_isRecording) {
      final last = _lastRidePosition;
      var segmentDistance = 0.0;
      if (last != null) {
        segmentDistance = Geolocator.distanceBetween(
          last.latitude,
          last.longitude,
          position.latitude,
          position.longitude,
        );
      }
      _recorder.addPosition(
        timestamp: position.timestamp,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        speedKmh: math.max(0.0, position.speed * 3.6),
        segmentDistanceMeters: segmentDistance,
      );
      _lastRidePosition = position;
    }

    if (mounted) setState(() {});
    if (previous == null && position.accuracy > _maxAcceptedAccuracyMeters) {
      _showMessage(
        'Sinyal GPS belum akurat. Pindah ke area terbuka sebelum mulai.',
      );
    }
  }

  Future<void> _startRide() async {
    final position = _position;
    if (position == null) {
      if (!_isListening) {
        await _enableGps();
      } else {
        _showMessage(
          'Menunggu posisi GPS. Biarkan MotoTrack terbuka sampai akurasi membaik.',
        );
      }
      return;
    }
    if (DateTime.now().difference(position.timestamp) >
        const Duration(seconds: 5)) {
      _showMessage('Sinyal GPS sudah lama. Tunggu pembaruan posisi terbaru.');
      return;
    }
    if (position.accuracy > _maxAcceptedAccuracyMeters) {
      _showMessage(
        'Akurasi GPS terlalu rendah. Pindah ke area terbuka dan tunggu.',
      );
      return;
    }
    if (position.speed.isFinite && position.speed * 3.6 > 5) {
      _showMessage('Mulai rekaman saat motor berhenti di tempat yang aman.');
      return;
    }

    final timestamp = position.timestamp;
    _recorder.start(
      timestamp: timestamp,
      speedKmh: math.max(0.0, position.speed * 3.6),
      latitude: position.latitude,
      longitude: position.longitude,
    );
    _lastRidePosition = position;
    setState(() {
      _isRecording = true;
      _displayElapsedSeconds = 0;
    });
    _displayTimer?.cancel();
    _displayTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isRecording) return;
      final start = _recorder.startedAt;
      if (start == null) return;
      setState(() {
        _displayElapsedSeconds =
            DateTime.now().difference(start).inMicroseconds / 1000000;
      });
    });
  }

  Future<void> _finishRide() async {
    _displayTimer?.cancel();
    final endedAt = DateTime.now();
    final activity = _recorder.finish(
      endedAt: endedAt,
      motorcycle: _motorcycle,
      isTouring: _isTouring,
    );
    if (mounted) {
      setState(() {
        _isRecording = false;
        _isListening = false;
        _position = null;
        _lastRidePosition = null;
      });
    }
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    if (activity == null) return;

    if (activity.distanceMeters < 20 || activity.movingSeconds < 3) {
      _showMessage('Perjalanan terlalu singkat untuk disimpan.');
      return;
    }

    setState(() => _activities.insert(0, activity));
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        _historyKey,
        jsonEncode(_activities.map((item) => item.toJson()).toList()),
      );
      _showMessage('Perjalanan disimpan. Bagikan hasilnya jika mau.');
    } catch (error) {
      _showMessage('Perjalanan selesai tetapi gagal disimpan: $error');
    }
  }

  Future<void> _openSharePage(RideActivity activity) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ActivitySharePage(activity: activity),
      ),
    );
  }

  Future<void> _editMotorcycle() async {
    final controller = TextEditingController(
      text: _motorcycle == 'Motor saya' ? '' : _motorcycle,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Motor saya'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Merek dan tipe',
            hintText: 'Contoh: Honda Vario 160',
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('BATAL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('SIMPAN'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;

    final value = result.trim();
    if (value.isEmpty) {
      _showMessage('Nama motor belum diisi.');
      return;
    }
    setState(() => _motorcycle = value);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_motorcycleKey, value);
    } catch (error) {
      _showMessage('Nama motor gagal disimpan: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF111D32), _background, Color(0xFF101326)],
          ),
        ),
        child: SafeArea(
          child: IndexedStack(
            index: _selectedTab,
            children: [_buildRidePage(), _buildHistoryPage()],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        backgroundColor: _surfaceRaised,
        indicatorColor: _accent.withValues(alpha: 0.16),
        destinations: const [
          NavigationDestination(
            icon: Icon(CupertinoIcons.map),
            selectedIcon: Icon(CupertinoIcons.map_fill),
            label: 'Perjalanan',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.clock),
            label: 'Aktivitas',
          ),
        ],
      ),
    );
  }

  Widget _buildRidePage() {
    final currentSpeedKmh = _position == null
        ? 0.0
        : math.max(0.0, _position!.speed * 3.6);
    final averageSpeedKmh = _recorder.movingSeconds <= 0
        ? 0.0
        : _recorder.distanceMeters / _recorder.movingSeconds * 3.6;
    final accuracy = _position?.accuracy;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _buildHeader(),
              const SizedBox(height: 22),
              _buildVehicleCard(),
              const SizedBox(height: 12),
              _buildTouringSelector(),
              const SizedBox(height: 12),
              _buildGpsCard(accuracy),
              const SizedBox(height: 16),
              _buildMapSection(
                routePoints: _recorder.routePoints,
                live: _isRecording,
                followPosition: _isListening,
                mapCenter: _position == null
                    ? null
                    : map_math.LatLng(
                        _position!.latitude,
                        _position!.longitude,
                      ),
                title: _isRecording
                    ? 'RUTE LANGSUNG'
                    : _recorder.routePoints.isNotEmpty
                    ? 'RUTE TERAKHIR'
                    : 'PETA PERJALANAN',
              ),
              const SizedBox(height: 12),
              _buildMainSpeedCard(currentSpeedKmh),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'JARAK',
                      value:
                          '${(_recorder.distanceMeters / 1000).toStringAsFixed(2)} km',
                      icon: Icons.route,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'RATA-RATA',
                      value: '${averageSpeedKmh.toStringAsFixed(1)} km/j',
                      icon: Icons.speed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'DURASI',
                      value: formatRideDuration(_displayElapsedSeconds),
                      icon: Icons.timer_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'WAKTU JALAN',
                      value: formatRideDuration(_recorder.movingSeconds),
                      icon: Icons.two_wheeler,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _buildRecordButton(),
              const SizedBox(height: 12),
              _buildSafetyNote(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildMapSection({
    required List<RideRoutePoint> routePoints,
    required bool live,
    required bool followPosition,
    required map_math.LatLng? mapCenter,
    required String title,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            if (live)
              const Text(
                'GPS',
                style: TextStyle(
                  color: _accent,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _RideRouteMap(
          routePoints: routePoints,
          isLive: live,
          followPosition: followPosition,
          mapCenter: mapCenter,
          showMapWithoutRoute: true,
          height: 260,
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_accent, _glassViolet],
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: _accent.withValues(alpha: 0.24),
                blurRadius: 18,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(
            Icons.two_wheeler_rounded,
            color: Color(0xFF10182B),
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MOTOTRACK',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.8,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'RIDE TRACKER',
              style: TextStyle(
                fontSize: 10,
                color: _muted,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _outline),
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _isRecording ? _accent : _muted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                _isRecording ? 'REKAM' : 'SIAP',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleCard() {
    return InkWell(
      onTap: _isRecording ? null : _editMotorcycle,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _outline),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.two_wheeler, color: _accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MOTOR SAYA',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _motorcycle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (!_isRecording)
              const Icon(Icons.edit_outlined, color: _muted, size: 19),
          ],
        ),
      ),
    );
  }

  Widget _buildTouringSelector() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _outline),
      ),
      child: Row(
        children: [
          const Icon(Icons.landscape_outlined, color: _accent, size: 21),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'JENIS PERJALANAN',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Tandai jika sedang touring',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(value: true, label: Text('TOUR')),
              ButtonSegment<bool>(value: false, label: Text('BIASA')),
            ],
            selected: {_isTouring},
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              textStyle: const WidgetStatePropertyAll(
                TextStyle(fontWeight: FontWeight.w800, fontSize: 10),
              ),
            ),
            onSelectionChanged: _isRecording
                ? null
                : (selection) => setState(() => _isTouring = selection.first),
          ),
        ],
      ),
    );
  }

  Widget _buildGpsCard(double? accuracy) {
    final ready = _position != null;
    final gpsFresh =
        ready &&
        DateTime.now().difference(_position!.timestamp) <
            const Duration(seconds: 5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outline),
      ),
      child: Row(
        children: [
          Icon(
            gpsFresh ? CupertinoIcons.location_solid : CupertinoIcons.location,
            color: gpsFresh ? _accent : _muted,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gpsFresh ? 'GPS TERHUBUNG' : 'MENUNGGU GPS',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _gpsError ??
                      (ready
                          ? 'Akurasi posisi ±${accuracy!.toStringAsFixed(0)} m'
                          : 'GPS aktif diperlukan untuk mulai merekam'),
                  style: TextStyle(
                    fontSize: 10,
                    color: _gpsError == null ? _muted : Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
          if (!gpsFresh && !_isRecording)
            TextButton(
              onPressed: _isListening && !_gpsSearchTimedOut
                  ? null
                  : _enableGps,
              child: Text(
                _gpsSearchTimedOut
                    ? 'ULANGI'
                    : _isListening
                    ? 'MENCARI'
                    : 'AKTIFKAN',
              ),
            )
          else if (gpsFresh)
            const Icon(
              CupertinoIcons.checkmark_circle_fill,
              color: _accent,
              size: 19,
            ),
        ],
      ),
    );
  }

  Widget _buildMainSpeedCard(double speedKmh) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 23, horizontal: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xE62B425C), Color(0xC817263B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _outline),
      ),
      child: Column(
        children: [
          Text(
            _isRecording ? 'KECEPATAN SAAT INI' : 'SIAP JALAN',
            style: const TextStyle(
              color: _muted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.7,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _position == null ? '--' : speedKmh.toStringAsFixed(0),
                style: const TextStyle(
                  fontSize: 76,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -3,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'km/j',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecordButton() {
    final currentPosition = _position;
    final ready =
        currentPosition != null &&
        currentPosition.accuracy <= _maxAcceptedAccuracyMeters &&
        DateTime.now().difference(currentPosition.timestamp) <
            const Duration(seconds: 5);

    if (_isRecording) {
      return SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton.icon(
          onPressed: _finishRide,
          icon: const Icon(CupertinoIcons.stop_circle_fill),
          label: const Text('SELESAIKAN PERJALANAN'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFF7F92),
            foregroundColor: const Color(0xFF210B17),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: _startRide,
        icon: Icon(
          ready ? CupertinoIcons.play_arrow_solid : CupertinoIcons.location,
        ),
        label: Text(ready ? 'MULAI PERJALANAN' : 'AKTIFKAN GPS'),
        style: FilledButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: const Color(0xFF10182B),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
  }

  Widget _buildSafetyNote() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF171610),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF38331C)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: Color(0xFFEACD65), size: 17),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'GPS dipakai selama rekaman dan disimpan lokal. Pasang HP dengan aman; jangan operasikan aplikasi saat berkendara.',
              style: TextStyle(
                color: Color(0xFFB8AF8E),
                height: 1.4,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryPage() {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const Text(
                'AKTIVITAS',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${_activities.length} perjalanan tersimpan di perangkat',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 18),
              if (_activities.isEmpty)
                _buildEmptyState()
              else
                ..._activities.map(_buildActivityCard),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _outline),
      ),
      child: const Column(
        children: [
          Icon(CupertinoIcons.map, color: _muted, size: 36),
          SizedBox(height: 12),
          Text(
            'Belum ada perjalanan',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 5),
          Text(
            'Mulai rekam untuk melihat statistik perjalanan di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(RideActivity activity) {
    final routePoints = activity.routePoints;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _outline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  activity.isTouring ? Icons.landscape : Icons.two_wheeler,
                  color: _accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.motorcycle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${activity.isTouring ? 'TOURING' : 'PERJALANAN'}  ·  ${formatRideDate(activity.startedAt)}',
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Bagikan sebagai gambar',
                onPressed: () => _openSharePage(activity),
                icon: const Icon(CupertinoIcons.share, color: _accent),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: _outline),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: _RideRouteMap(
              routePoints: routePoints,
              isLive: false,
              height: 170,
              noRouteMessage: 'Rute tidak tersedia untuk aktivitas ini',
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: _outline),
          ),
          Row(
            children: [
              _ActivityValue(
                label: 'JARAK',
                value:
                    '${(activity.distanceMeters / 1000).toStringAsFixed(2)} km',
              ),
              _ActivityValue(
                label: 'DURASI',
                value: formatRideDuration(activity.durationSeconds),
              ),
              _ActivityValue(
                label: 'RATA-RATA',
                value: '${activity.averageSpeedKmh.toStringAsFixed(1)} km/j',
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              const Icon(Icons.two_wheeler, color: _muted, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Waktu bergerak ${formatRideDuration(activity.movingSeconds)}',
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
              ),
              Text(
                'MAX ${activity.maxSpeedKmh.toStringAsFixed(0)} km/j',
                style: const TextStyle(
                  color: _accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openSharePage(activity),
              icon: const Icon(Icons.image_outlined, size: 16),
              label: const Text('BAGIKAN GAMBAR'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: _accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityValue extends StatelessWidget {
  const _ActivityValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _RideRouteMap extends StatefulWidget {
  const _RideRouteMap({
    required this.routePoints,
    required this.isLive,
    required this.height,
    this.followPosition = false,
    this.mapCenter,
    this.showMapWithoutRoute = false,
    this.noRouteMessage = 'Rute akan terlihat di peta selama perjalanan.',
    this.allowExpand = true,
  });

  final List<RideRoutePoint> routePoints;
  final bool isLive;
  final double height;
  final bool followPosition;
  final map_math.LatLng? mapCenter;
  final bool showMapWithoutRoute;
  final String noRouteMessage;
  final bool allowExpand;

  @override
  State<_RideRouteMap> createState() => _RideRouteMapState();
}

class _RideRouteMapState extends State<_RideRouteMap> {
  final MapController _mapController = MapController();
  bool _isMapReady = false;
  int _lastRoutePointCount = 0;

  List<map_math.LatLng> get _coordinates => widget.routePoints
      .map((point) => map_math.LatLng(point.latitude, point.longitude))
      .toList(growable: false);

  @override
  void didUpdateWidget(covariant _RideRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.routePoints.length;
    final center = widget.mapCenter;
    final centerChanged = center != oldWidget.mapCenter;
    if (widget.followPosition &&
        center != null &&
        (centerChanged || count > _lastRoutePointCount)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isMapReady) return;
        _mapController.move(center, _mapController.camera.zoom);
      });
    }
    _lastRoutePointCount = count;
  }

  Future<void> _openExpandedMap() async {
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          backgroundColor: _background,
          appBar: AppBar(
            title: Text(widget.isLive ? 'RUTE LANGSUNG' : 'RUTE PERJALANAN'),
            backgroundColor: _background,
          ),
          body: _RideRouteMap(
            routePoints: widget.routePoints,
            isLive: widget.isLive,
            followPosition: widget.followPosition,
            mapCenter: widget.mapCenter,
            showMapWithoutRoute: widget.showMapWithoutRoute,
            height: MediaQuery.sizeOf(context).height,
            allowExpand: false,
            noRouteMessage: widget.noRouteMessage,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shouldShowMap =
        widget.routePoints.isNotEmpty || widget.showMapWithoutRoute;
    if (!shouldShowMap) {
      return Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _outline),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.map_outlined, size: 31, color: _muted),
            const SizedBox(height: 8),
            Text(
              widget.noRouteMessage,
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final coordinates = _coordinates;
    final initialCenter =
        widget.mapCenter ??
        (coordinates.isEmpty
            ? const map_math.LatLng(-2.5, 118)
            : coordinates.last);
    final options = MapOptions(
      initialCenter: initialCenter,
      initialZoom: coordinates.isEmpty && widget.mapCenter == null ? 5 : 15,
      initialCameraFit: coordinates.length > 1 && !widget.followPosition
          ? CameraFit.coordinates(
              coordinates: coordinates,
              padding: const EdgeInsets.all(42),
              maxZoom: 16,
            )
          : null,
      onMapReady: () {
        _isMapReady = true;
        _lastRoutePointCount = widget.routePoints.length;
        if (widget.followPosition && widget.mapCenter != null) {
          _mapController.move(widget.mapCenter!, 15);
        }
      },
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: options,
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.maslimm.mototrack',
                  maxNativeZoom: 19,
                ),
                if (coordinates.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: coordinates,
                        color: const Color(0xFF399DB8),
                        strokeWidth: 6,
                        borderColor: Colors.white,
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                if (coordinates.isNotEmpty)
                  MarkerLayer(
                    markers: [
                      if (coordinates.length > 1 || !widget.isLive)
                        Marker(
                          point: coordinates.first,
                          width: 26,
                          height: 26,
                          child: const Icon(
                            Icons.trip_origin,
                            size: 21,
                            color: Color(0xFF32A66B),
                            shadows: [
                              Shadow(color: Colors.white, blurRadius: 4),
                            ],
                          ),
                        ),
                      if (!widget.followPosition || widget.mapCenter == null)
                        Marker(
                          point: coordinates.last,
                          width: 32,
                          height: 32,
                          child: Icon(
                            widget.isLive
                                ? CupertinoIcons.location_north_fill
                                : Icons.flag_rounded,
                            size: 23,
                            color: const Color(0xFFE75555),
                            shadows: const [
                              Shadow(color: Colors.white, blurRadius: 4),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (widget.followPosition && widget.mapCenter != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: widget.mapCenter!,
                        width: 34,
                        height: 34,
                        child: const Icon(
                          CupertinoIcons.location_north_fill,
                          size: 27,
                          color: Color(0xFF237BDB),
                          shadows: [Shadow(color: Colors.white, blurRadius: 5)],
                        ),
                      ),
                    ],
                  ),
                SimpleAttributionLayer.singleLink(
                  text: 'OpenStreetMap contributors',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                    mode: LaunchMode.externalApplication,
                  ),
                  foregroundColor: const Color(0xFF20252E),
                  backgroundColor: Colors.white.withValues(alpha: 0.9),
                ),
              ],
            ),
            Positioned(
              left: 10,
              top: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _background.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  child: Text(
                    widget.mapCenter == null && widget.followPosition
                        ? 'MENCARI GPS'
                        : widget.mapCenter == null && coordinates.isEmpty
                        ? 'AKTIFKAN GPS'
                        : widget.isLive && coordinates.length < 2
                        ? 'MENUNGGU RUTE'
                        : widget.mapCenter != null && coordinates.isEmpty
                        ? 'LOKASI SAYA'
                        : 'RUTE · ${widget.routePoints.length} TITIK',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 34,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _background.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    widget.mapCenter == null
                        ? 'Aktifkan GPS untuk melihat jalan sekitar'
                        : 'Peta perlu internet · rute tersimpan lokal',
                    style: TextStyle(color: Colors.white, fontSize: 8),
                  ),
                ),
              ),
            ),
            if (widget.allowExpand)
              Positioned(
                right: 9,
                top: 9,
                child: Material(
                  color: _background.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(10),
                  child: IconButton(
                    tooltip: 'Perbesar peta',
                    onPressed: _openExpandedMap,
                    icon: const Icon(
                      Icons.fullscreen,
                      color: Colors.white,
                      size: 21,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            if (widget.allowExpand &&
                widget.followPosition &&
                widget.mapCenter != null)
              Positioned(
                right: 10,
                bottom: 34,
                child: Material(
                  color: _background.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(12),
                  child: IconButton(
                    tooltip: 'Kembali ke lokasi saya',
                    onPressed: () {
                      _mapController.move(widget.mapCenter!, 15);
                    },
                    icon: const Icon(
                      CupertinoIcons.location_north_fill,
                      color: Colors.white,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
