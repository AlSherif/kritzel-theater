// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'bench_stats.dart';
import 'board.dart';

/// The frame-time bench (plan media-painter, T5; the look check's `perf_page.dart`): for each
/// look the home-like board as after an app start (slow), then twice as on a later visit
/// (faster), noting every frame's build and raster time while the board draws in. The result is
/// shown and printed, one `[look-bench] {…}` line per case.
class BenchPage extends StatefulWidget {
  const BenchPage({super.key, required this.catalog});

  final LookCatalog catalog;

  @override
  State<BenchPage> createState() => _BenchPageState();
}

class _BenchPageState extends State<BenchPage> {
  final List<FrameTiming> _frames = [];
  final List<Map<String, Object>> _rows = [];
  late final List<GalleryLook> _looks = galleryLooks(widget.catalog);
  GalleryLook? _look;
  DrawIn _drawIn = DrawIn.first;
  int _mount = 0;
  bool _show = false, _done = false;
  String _status = 'Starting';
  Map<String, Object>? _device;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) => _frames.addAll(timings);

  Future<void> _pause(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// Waits until the painter's resources are there (the tooth and the pen fonts load at start).
  Future<void> _untilReady(MediaHost host) async {
    for (var i = 0; i < 200 && host.resources == null; i++) {
      await _pause(50);
    }
  }

  /// Waits until nothing has been drawing for a third of a second (20 s at most).
  Future<void> _untilDrawn() async {
    var idle = 0;
    for (var i = 0; i < 400 && idle < 6; i++) {
      await _pause(50);
      idle =
          SchedulerBinding.instance.transientCallbackCount == 0 ? idle + 1 : 0;
    }
  }

  /// The seconds between the first and the last frame that was drawn.
  double _secondsDrawn() => _frames.length < 2
      ? 0
      : (_frames.last.timestampInMicroseconds(FramePhase.vsyncStart) -
              _frames.first.timestampInMicroseconds(FramePhase.vsyncStart)) /
          1e6;

  Future<void> _run() async {
    final view = View.of(context);
    final host = PictureCacheScope.of(context);
    final device = _device = {
      'os': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'device': const String.fromEnvironment('BENCH_DEVICE'),
      'size': '${(view.physicalSize.width / view.devicePixelRatio).round()} x '
          '${(view.physicalSize.height / view.devicePixelRatio).round()}',
      'pixel_ratio': view.devicePixelRatio,
      'refresh_rate': view.display.refreshRate,
      'mode': kProfileMode ? 'profile' : (kReleaseMode ? 'release' : 'debug'),
    };
    await _untilReady(host);
    await _pause(1500);
    for (final look in _looks) {
      if (!mounted) return;
      // as after an app start: nothing kept
      host.cache.clear();
      for (final visit in const ['first', 'later', 'later again']) {
        setState(() {
          _show = false;
          _status = '${look.title} · $visit';
        });
        await _pause(1300);
        if (!mounted) return;
        _frames.clear();
        setState(() {
          _look = look;
          _drawIn = visit == 'first' ? DrawIn.first : DrawIn.later;
          _show = true;
          _mount++;
        });
        await _untilDrawn();
        // the timings of the last frames arrive up to a second later
        await _pause(1300);
        final seconds = _secondsDrawn();
        final row =
            benchStats(look: look.id, visit: visit, seconds: seconds, frames: [
          for (final f in _frames)
            (
              build: f.buildDuration.inMicroseconds / 1000,
              raster: f.rasterDuration.inMicroseconds / 1000
            ),
        ]);
        row['cache_mb'] = (host.cache.bytes / 104857.6).round() / 10;
        _rows.add(row);
        // ignore: avoid_print
        print('[look-bench] ${jsonEncode(row)}');
      }
    }
    device['slow_device_fallback'] = host.slowDevice;
    // ignore: avoid_print
    print('[look-bench] done ${jsonEncode(device)}');
    if (mounted) {
      setState(() {
        _show = false;
        _done = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_show && _look != null) {
      return HomeBoard(key: ValueKey(_mount), look: _look!, drawIn: _drawIn);
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFBF8EF),
      body: SafeArea(
        child: _done
            ? ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  const Text('The home-like board drawing in: frame times',
                      style: TextStyle(fontSize: 18)),
                  Text(jsonEncode(_device),
                      style: const TextStyle(fontSize: 11)),
                  const SizedBox(height: 8),
                  for (final r in _rows)
                    Text(
                      '${r['look']} · ${r['visit']}: ${r['seconds']} s, ${r['frames']} frames\n'
                      '  build ${r['build_p50']} / ${r['build_p90']} / ${r['build_max']} ms, '
                      'raster ${r['raster_p50']} / ${r['raster_p90']} / ${r['raster_max']} ms, '
                      'over 16.7 ms: ${r['over_16']}, over 33 ms: ${r['over_33']}',
                      style: const TextStyle(fontSize: 12.5, height: 1.35),
                    ),
                ],
              )
            : Center(
                child: Text(_status,
                    key: const ValueKey('bench-status'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16))),
      ),
    );
  }
}
