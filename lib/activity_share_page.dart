import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:latlong2/latlong.dart' as map_math;
import 'package:material_ui/material_ui.dart';
import 'package:mototrack/ride_activity.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _shareBackground = Color(0xFF090E1B);
const _shareAccent = Color(0xFF7DE6FF);
const _shareViolet = Color(0xFFB6A5FF);
const _routeAccent = Color(0xFF65DFFF);

class ActivitySharePage extends StatefulWidget {
  const ActivitySharePage({required this.activity, super.key});

  final RideActivity activity;

  @override
  State<ActivitySharePage> createState() => _ActivitySharePageState();
}

class _ActivitySharePageState extends State<ActivitySharePage> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isBusy = false;

  Future<({File file, String name})> _renderShareImage() async {
    final cardContext = _cardKey.currentContext;
    final renderObject = cardContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Kartu aktivitas belum siap dirender.');
    }

    final image = await renderObject.toImage(pixelRatio: 3);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Gambar aktivitas tidak bisa dibuat.');
      }

      final date = widget.activity.startedAt.toLocal();
      final name =
          'mototrack-${date.year}${date.month.toString().padLeft(2, '0')}'
          '${date.day.toString().padLeft(2, '0')}-'
          '${date.hour.toString().padLeft(2, '0')}'
          '${date.minute.toString().padLeft(2, '0')}'
          '${date.second.toString().padLeft(2, '0')}.png';
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}${Platform.pathSeparator}$name');
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      await file.writeAsBytes(bytes, flush: true);
      return (file: file, name: name);
    } finally {
      image.dispose();
    }
  }

  Future<void> _saveImage() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    File? file;
    try {
      final rendered = await _renderShareImage();
      file = rendered.file;
      final result = await ImageGallerySaverPlus.saveFile(
        rendered.file.path,
        name: rendered.name.replaceFirst('.png', ''),
      );
      if (result is! Map || result['isSuccess'] != true) {
        throw StateError('Galeri menolak penyimpanan gambar: $result');
      }
      _showMessage('Gambar tersimpan di Galeri.');
    } catch (error) {
      _showMessage('Gagal menyimpan gambar: $error');
    } finally {
      if (file != null && await file.exists()) await file.delete();
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareImage() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    File? file;
    try {
      final rendered = await _renderShareImage();
      file = rendered.file;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              rendered.file.path,
              mimeType: 'image/png',
              name: rendered.name,
            ),
          ],
          text: widget.activity.toShareText(),
          subject: 'Perjalanan MotoTrack',
        ),
      );
    } catch (error) {
      _showMessage('Gagal membagikan gambar: $error');
    } finally {
      if (file != null && await file.exists()) await file.delete();
      if (mounted) setState(() => _isBusy = false);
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
      backgroundColor: _shareBackground,
      appBar: AppBar(
        backgroundColor: _shareBackground,
        leading: IconButton(
          tooltip: 'Tutup',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(CupertinoIcons.xmark),
        ),
        title: const Text(
          'BAGIKAN AKTIVITAS',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.min(
                    360.0,
                    math.min(
                      constraints.maxWidth - 28,
                      constraints.maxHeight * 9 / 16,
                    ),
                  );
                  return Center(
                    child: RepaintBoundary(
                      key: _cardKey,
                      child: SizedBox(
                        width: width,
                        height: width * 16 / 9,
                        child: _ActivityStoryCard(activity: widget.activity),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBusy ? null : _saveImage,
                      icon: const Icon(CupertinoIcons.square_arrow_down),
                      label: const Text('SIMPAN GAMBAR'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFF3B424D)),
                        minimumSize: const Size.fromHeight(48),
                        textStyle: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isBusy ? null : _shareImage,
                      icon: const Icon(CupertinoIcons.share_up, size: 19),
                      label: const Text('BAGIKAN GAMBAR'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _shareAccent,
                        foregroundColor: const Color(0xFF10182B),
                        minimumSize: const Size.fromHeight(48),
                        textStyle: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isBusy)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Menyiapkan gambar...',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActivityStoryCard extends StatelessWidget {
  const _ActivityStoryCard({required this.activity});

  final RideActivity activity;

  @override
  Widget build(BuildContext context) {
    final route = activity.routePoints
        .map((point) => map_math.LatLng(point.latitude, point.longitude))
        .toList(growable: false);
    final initialCenter = route.isEmpty
        ? const map_math.LatLng(-2.5, 118)
        : route.last;
    final date = activity.startedAt.toLocal();
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (route.isEmpty)
            const ColoredBox(color: Color(0xFF17263B))
          else
            FlutterMap(
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: 15,
                backgroundColor: const Color(0xFFE8E6E0),
                initialCameraFit: route.length > 1
                    ? CameraFit.coordinates(
                        coordinates: route,
                        padding: const EdgeInsets.fromLTRB(36, 80, 36, 250),
                        maxZoom: 15,
                      )
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.maslimm.mototrack',
                  maxNativeZoom: 19,
                ),
                if (route.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route,
                        color: _routeAccent,
                        strokeWidth: 6,
                        borderColor: Colors.white,
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                if (route.isNotEmpty)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: route.first,
                        width: 23,
                        height: 23,
                        child: const Icon(
                          Icons.trip_origin,
                          color: Color(0xFF2C9B60),
                          size: 20,
                          shadows: [Shadow(color: Colors.white, blurRadius: 4)],
                        ),
                      ),
                      Marker(
                        point: route.last,
                        width: 27,
                        height: 27,
                        child: const Icon(
                          Icons.location_on,
                          color: _shareViolet,
                          size: 25,
                          shadows: [Shadow(color: Colors.white, blurRadius: 4)],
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
                  backgroundColor: Colors.white.withValues(alpha: 0.88),
                ),
              ],
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.38),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.08),
                      const Color(0xFF111A2B).withValues(alpha: 0.82),
                      const Color(0xFF090E1B),
                    ],
                    stops: const [0, 0.2, 0.42, 0.72, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 21, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [_shareAccent, _shareViolet],
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.58),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _shareAccent.withValues(alpha: 0.26),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.two_wheeler_rounded,
                          color: Color(0xFF10182B),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 9),
                      const Flexible(
                        child: Text(
                          'MOTOTRACK',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 5),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE61A2940),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _shareAccent.withValues(alpha: 0.78),
                          ),
                        ),
                        child: Text(
                          activity.isTouring ? 'TOURING' : 'RIDE',
                          style: const TextStyle(
                            color: _shareAccent,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$dateText  ·  ${activity.motorcycle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'DISTANCE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${(activity.distanceMeters / 1000).toStringAsFixed(2)} km',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      height: 1.08,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _StoryMetric(
                          label: 'DURATION',
                          value: _formatStoryDuration(activity.durationSeconds),
                        ),
                      ),
                      Expanded(
                        child: _StoryMetric(
                          label: 'AVG SPEED',
                          value:
                              '${activity.averageSpeedKmh.toStringAsFixed(1)} km/j',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      Expanded(
                        child: _StoryMetric(
                          label: 'MOVING TIME',
                          value: _formatStoryDuration(activity.movingSeconds),
                        ),
                      ),
                      Expanded(
                        child: _StoryMetric(
                          label: 'TOP SPEED',
                          value:
                              '${activity.maxSpeedKmh.toStringAsFixed(0)} km/j',
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.map,
                        color: _shareAccent,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        route.isEmpty
                            ? 'MOTO ACTIVITY'
                            : 'RUTE GPS  ·  PETA © OPENSTREETMAP',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ride safe. Take the long way.',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryMetric extends StatelessWidget {
  const _StoryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            shadows: [Shadow(color: Colors.black, blurRadius: 5)],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
            shadows: [Shadow(color: Colors.black, blurRadius: 5)],
          ),
        ),
      ],
    );
  }
}

String _formatStoryDuration(double seconds) {
  final duration = Duration(seconds: seconds.round());
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final remainderSeconds = duration.inSeconds.remainder(60);
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '${minutes}m ${remainderSeconds}s';
  return '${remainderSeconds}s';
}
