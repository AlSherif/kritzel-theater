// SPDX-License-Identifier: AGPL-3.0-or-later

/// What this device remembers about the spoken screen hints (plan screen-hints, Decisions 4 and 7):
/// whether hints play by themselves, and which hints were heard.
///
/// A hint is known by its screen id (e.g. `home`, `scan.adjust`). The memory is a plain set of
/// ids per device (not per language): ids it doesn't know (a hint a later version removed, or a
/// newer app's) are kept and simply never asked for (ADR-0026). Reads never fail: an unavailable
/// store answers "hints off" and "heard", so nothing plays by itself.
abstract interface class HintMemory {
  /// Hints play by themselves the first time a screen opens (on by default).
  Future<bool> hintsOn();

  Future<void> setHintsOn(bool on);

  /// The hint [id] was heard (or started) on this device.
  Future<bool> heard(String id);

  Future<void> markHeard(String id);

  /// Every hint plays once more by itself ("Play all hints again").
  Future<void> forgetAll();
}

/// A [HintMemory] in memory (tests; a store that can't be used).
final class InMemoryHintMemory implements HintMemory {
  InMemoryHintMemory({bool on = true, Iterable<String> heard = const []})
      : _on = on,
        _heard = {...heard};

  /// A memory that has heard every hint: nothing plays by itself (the tests' default, plan
  /// screen-hints, Decision 8).
  InMemoryHintMemory.allHeard()
      : _on = true,
        _heard = {},
        _allHeard = true;

  bool _on;
  final Set<String> _heard;
  var _allHeard = false;

  /// The ids heard so far (tests).
  Set<String> get heardIds => {..._heard};

  @override
  Future<bool> hintsOn() async => _on;

  @override
  Future<void> setHintsOn(bool on) async => _on = on;

  @override
  Future<bool> heard(String id) async => _allHeard || _heard.contains(id);

  @override
  Future<void> markHeard(String id) async => _heard.add(id);

  @override
  Future<void> forgetAll() async {
    _allHeard = false;
    _heard.clear();
  }
}
