// SPDX-License-Identifier: AGPL-3.0-or-later

// How the screens bench (plan design-speed-check, T1) watches frames and touches a screen from
// inside the app, without a test harness. It uses no look (see `library.dart`).

import 'dart:async';
import 'dart:ui' show FramePhase;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Every frame since [clear], from Flutter's frame timings.
final class FrameWatch {
  FrameWatch() {
    SchedulerBinding.instance.addTimingsCallback(_frames.addAll);
  }

  final List<FrameTiming> _frames = [];

  void clear() => _frames.clear();

  /// The frames so far, once the last ones were reported (up to 100 ms later in a debug or
  /// profile build).
  Future<List<FrameTiming>> read() async {
    await pause(250);
    return [..._frames];
  }

  /// The seconds from the first to the last of [frames].
  static double secondsOf(List<FrameTiming> frames) => frames.length < 2
      ? 0
      : (frames.last.timestampInMicroseconds(FramePhase.vsyncStart) -
              frames.first.timestampInMicroseconds(FramePhase.vsyncStart)) /
          1e6;
}

Future<void> pause(int milliseconds) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));

/// Waits until nothing has been moving for half a second, [atMost] seconds at most. Returns
/// false where something still moves then (a screen that never rests).
Future<bool> untilStill({double atMost = 8}) async {
  final clock = Stopwatch()..start();
  var idle = 0;
  while (clock.elapsedMilliseconds < atMost * 1000) {
    await pause(50);
    final binding = SchedulerBinding.instance;
    idle = binding.transientCallbackCount == 0 && !binding.hasScheduledFrame
        ? idle + 1
        : 0;
    if (idle >= 10) return true;
  }
  return false;
}

/// The elements in the tree that [test] accepts, in tree order (so the last one is on the
/// route on top). Offstage routes are left out.
List<Element> findAll(bool Function(Element element) test) {
  final found = <Element>[];
  void visit(Element element) {
    if (test(element)) found.add(element);
    element.debugVisitOnstageChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

/// The topmost element with the [ValueKey] [key], or null.
Element? findKey(String key) =>
    findAll((e) => e.widget.key == ValueKey(key)).lastOrNull;

/// Waits up to five seconds for the element with [key].
Future<Element> waitForKey(String key) async {
  for (var i = 0; i < 100; i++) {
    final found = findKey(key);
    if (found != null) return found;
    await pause(50);
  }
  throw StateError('no widget with the key $key');
}

Rect _rectOf(Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

var _pointer = 9000;

/// Brings [key] into view and taps it.
Future<void> tapKey(String key) async {
  final element = await waitForKey(key);
  await Scrollable.ensureVisible(element, alignment: 0.5);
  await pause(100);
  final at = _rectOf(element).center;
  final pointer = ++_pointer;
  final binding = GestureBinding.instance;
  binding.handlePointerEvent(PointerDownEvent(pointer: pointer, position: at));
  await pause(60);
  binding.handlePointerEvent(PointerUpEvent(pointer: pointer, position: at));
}

/// Drags the middle of [key] there and back (a fifth of its width, at least 60 points), a move
/// per frame for [milliseconds].
Future<void> dragKey(String key, {int milliseconds = 1200}) async {
  final element = await waitForKey(key);
  final rect = _rectOf(element);
  final reach = (rect.width / 5).clamp(60.0, 200.0);
  final pointer = ++_pointer;
  final binding = GestureBinding.instance;
  final clock = Stopwatch()..start();
  var last = rect.center;
  binding
      .handlePointerEvent(PointerDownEvent(pointer: pointer, position: last));
  while (clock.elapsedMilliseconds < milliseconds) {
    await SchedulerBinding.instance.endOfFrame;
    final t = clock.elapsedMilliseconds / milliseconds;
    final next =
        rect.center + Offset(reach, reach / 3) * (t < 0.5 ? 2 * t : 2 - 2 * t);
    binding.handlePointerEvent(
        PointerMoveEvent(pointer: pointer, position: next, delta: next - last));
    last = next;
  }
  binding.handlePointerEvent(PointerUpEvent(pointer: pointer, position: last));
}

/// The largest upright list of the route on top that has something below its edge, or null.
ScrollPosition? _mainList() {
  ScrollPosition? best;
  for (final element in findAll((e) => e.widget is Scrollable)) {
    final state = (element as StatefulElement).state as ScrollableState;
    final position = state.position;
    if (position.axis != Axis.vertical ||
        !position.hasContentDimensions ||
        position.maxScrollExtent < 40) {
      continue;
    }
    if (best == null || position.viewportDimension >= best.viewportDimension) {
      best = position;
    }
  }
  return best;
}

/// Scrolls the screen on top down by up to three screens in 1.5 s. False where it has no list
/// that scrolls.
Future<bool> scrollDown() async {
  final list = _mainList();
  if (list == null) return false;
  await list.animateTo(
      (list.pixels + list.viewportDimension * 3)
          .clamp(0.0, list.maxScrollExtent),
      duration: const Duration(milliseconds: 1500),
      curve: Curves.linear);
  return true;
}

/// Types [text] into the field [key] letter by letter, as the keyboard hands it over, with a
/// quarter of a second between the letters.
Future<void> typeInto(String key, String text) async {
  final field = await waitForKey(key);
  EditableTextState? editor;
  void visit(Element e) {
    if (e is StatefulElement && e.state is EditableTextState) {
      editor = e.state as EditableTextState;
    }
    e.visitChildren(visit);
  }

  visit(field);
  for (var i = 1; i <= text.length; i++) {
    editor!.userUpdateTextEditingValue(
        TextEditingValue(
            text: text.substring(0, i),
            selection: TextSelection.collapsed(offset: i)),
        SelectionChangedCause.keyboard);
    await pause(250);
  }
}
