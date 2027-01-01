// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../domain/drawable.dart';
import '../domain/slow_device_rule.dart';
import 'media_resources.dart';
import 'picture_cache.dart';

/// What the drawn elements below a [PictureCacheScope] share: the finished pictures, the
/// painter's resources once they are loaded, and whether elements draw in at all.
final class MediaHost extends ChangeNotifier {
  MediaHost({PictureCache? cache, SlowDeviceRule? slowDevices})
      : cache = cache ?? PictureCache(),
        _rule = slowDevices ?? SlowDeviceRule();

  final PictureCache cache;
  final SlowDeviceRule _rule;
  MediaResources? _resources;
  bool _lessMotion = false;
  int _drawing = 0;
  Duration? _lastFrame;

  /// The tooth and the pen fonts; null while they load (elements then show nothing yet).
  MediaResources? get resources => _resources;

  /// The family's switch "Less motion".
  bool get lessMotion => _lessMotion;

  /// True once the device was found too slow to draw in (plan Decision 6), for the rest of the
  /// app's run.
  bool get slowDevice => _rule.finishedOnly;

  /// Whether anything is drawing in at the moment.
  bool get drawing => _drawing > 0;

  /// Everything is simply there: no drawing in.
  bool get finishedOnly => _lessMotion || slowDevice;

  /// True when the resources could not be loaded: the elements stay empty for this run, and
  /// each reports itself done so no screen waits for a drawing that never comes.
  bool get loadFailed => _loadFailed;
  bool _loadFailed = false;

  void _setResources(MediaResources? value) {
    if (identical(value, _resources)) return;
    _resources = value;
    if (value != null) _loadFailed = false;
    notifyListeners();
  }

  void _setLoadFailed() {
    if (_loadFailed || _resources != null) return;
    _loadFailed = true;
    notifyListeners();
  }

  void _setLessMotion(bool value) {
    if (value == _lessMotion) return;
    _lessMotion = value;
    notifyListeners();
  }

  void Function(Drawable drawable)? _onDrawIn;

  /// The element [drawable] starts drawing in, stroke by stroke: told to the scope's
  /// `onDrawIn` (the look's sound of writing).
  void drawInStarted(Drawable drawable) => _onDrawIn?.call(drawable);

  /// An element started drawing in.
  void drawingStarted() {
    if (_drawing++ == 0) {
      _lastFrame = null;
      _rule.spellStarted();
    }
  }

  /// A frame in which an element drew in, at the frame's [timeStamp]; counted once per frame
  /// however many elements report it.
  void drawingFrame(Duration timeStamp) {
    final last = _lastFrame;
    if (last == timeStamp) return;
    _lastFrame = timeStamp;
    if (last == null) return;
    _rule.frame((timeStamp - last).inMicroseconds / 1000);
  }

  /// An element finished drawing in (or went away while drawing).
  void drawingEnded() {
    if (_drawing == 0) return;
    if (--_drawing > 0) return;
    final before = _rule.finishedOnly;
    _rule.spellEnded();
    if (_rule.finishedOnly != before) {
      // told after the frame: the elements listening may be building. The host may be gone
      // by then: when the whole tree goes away, the elements end their drawing first and
      // the scope disposes its host right after them, in the same frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
      SchedulerBinding.instance.ensureVisualUpdate();
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    cache.clear();
    super.dispose();
  }
}

/// The scope of the drawn elements (plan media-painter, Decision 4): one at the app's root. It
/// keeps the finished pictures within [budgetBytes], clears them on memory pressure and when
/// [look] changes (another preset), loads the painter's resources unless it is given them, and
/// carries the "less motion" flag and the slow-device fallback.
class PictureCacheScope extends StatefulWidget {
  const PictureCacheScope({
    super.key,
    this.resources,
    this.bundle,
    this.load,
    this.lessMotion = false,
    this.look,
    this.budgetBytes = PictureCache.defaultBudgetBytes,
    this.slowDevices,
    this.onDrawIn,
    required this.child,
  });

  /// Called when an element starts drawing in (not for one that is simply there): the look's
  /// sounds hang on it (plan motion-and-sound).
  final void Function(Drawable drawable)? onDrawIn;

  /// Resources loaded elsewhere (a test, a lab); the scope then loads and disposes none.
  final MediaResources? resources;

  /// Where the pen fonts are read from when the scope loads them (default: the app's bundle).
  final AssetBundle? bundle;

  /// How the scope loads the resources (default: [MediaResources.load] from [bundle]). When it
  /// throws, the elements stay empty and report themselves done ([MediaHost.loadFailed]).
  final Future<MediaResources> Function()? load;

  /// The family's switch "Less motion": everything is simply there.
  final bool lessMotion;

  /// What the look is known by (the preset's id); a change drops the kept pictures.
  final Object? look;

  final int budgetBytes;

  /// The slow-device rule (a test passes its own).
  final SlowDeviceRule? slowDevices;
  final Widget child;

  /// The nearest scope's host; the element is rebuilt when the host changes.
  static MediaHost of(BuildContext context) {
    final host = maybeOf(context);
    assert(host != null,
        'No PictureCacheScope above this widget: put one at the app\'s root.');
    return host!;
  }

  static MediaHost? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HostMarker>()?.notifier;

  @override
  State<PictureCacheScope> createState() => _PictureCacheScopeState();
}

class _PictureCacheScopeState extends State<PictureCacheScope>
    with WidgetsBindingObserver {
  late final MediaHost _host = MediaHost(
      cache: PictureCache(budgetBytes: widget.budgetBytes),
      slowDevices: widget.slowDevices);
  MediaResources? _own;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _host._setLessMotion(widget.lessMotion);
    _host._onDrawIn = widget.onDrawIn;
    if (widget.resources != null) {
      _host._setResources(widget.resources);
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final MediaResources loaded;
    try {
      loaded = await (widget.load?.call() ??
          MediaResources.load(bundle: widget.bundle));
    } on Object {
      // without resources the elements stay empty; nothing is logged
      if (mounted && widget.resources == null) _host._setLoadFailed();
      return;
    }
    if (!mounted || widget.resources != null) {
      loaded.dispose();
      return;
    }
    _own = loaded;
    _host._setResources(loaded);
  }

  @override
  void didUpdateWidget(PictureCacheScope old) {
    super.didUpdateWidget(old);
    _host._setLessMotion(widget.lessMotion);
    _host._onDrawIn = widget.onDrawIn;
    if (widget.look != old.look) _host.cache.clear();
    if (widget.resources != null) {
      _host._setResources(widget.resources);
    } else if (old.resources != null) {
      _host._setResources(_own);
      if (_own == null) _load();
    }
  }

  @override
  void didHaveMemoryPressure() => _host.cache.clear();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _host.dispose();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _HostMarker(notifier: _host, child: widget.child);
}

class _HostMarker extends InheritedNotifier<MediaHost> {
  const _HostMarker({required MediaHost super.notifier, required super.child});
}
