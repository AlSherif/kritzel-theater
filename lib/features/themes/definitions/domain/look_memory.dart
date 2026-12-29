// SPDX-License-Identifier: AGPL-3.0-or-later

/// What the app remembers about choosing the look on this device (plan look-setting): whether
/// the first-start question is still open, and which offers were made already, so none is made
/// twice. The ids are kept as they were stored (open ids, ADR-0026).
final class LookMemory {
  const LookMemory({
    this.firstStartDone = false,
    this.firstStartAsked = false,
    this.firstStartLook,
    this.offeredLookFor = const {},
    this.offeredAudienceFor = const {},
  });

  /// A device nothing is stored on yet: the question was neither asked nor answered.
  static const fresh = LookMemory();

  /// The first-start question is behind this install: it was answered ("Later" included), or
  /// the install had drawings or stories before the question existed (an update).
  final bool firstStartDone;

  /// The question was put in front of this install (it had no drawings and no stories then):
  /// it stays due until it is answered, whatever the library holds by then (the samples arrive
  /// right after the first start).
  final bool firstStartAsked;

  /// The look (its preset id) that was picked at the first start, while what the app shell
  /// does after that pick is still open; null once it is settled, after "Later" and on an
  /// install that was never asked. Kept over an app start, so a pick whose follow-up was cut
  /// short (the app was closed) is followed up at the next start. `themes` does not know what
  /// the shell does with it (it sets the story audience that goes with the look).
  final String? firstStartLook;

  /// The story audiences (their ids) the matching look was offered for.
  final Set<String> offeredLookFor;

  /// The looks (their preset ids) the matching story audience was offered for.
  final Set<String> offeredAudienceFor;

  /// Whether the first-start question is to be shown now.
  bool get firstStartDue => firstStartAsked && !firstStartDone;

  LookMemory copyWith({
    bool? firstStartDone,
    bool? firstStartAsked,
    Set<String>? offeredLookFor,
    Set<String>? offeredAudienceFor,
  }) =>
      LookMemory(
        firstStartDone: firstStartDone ?? this.firstStartDone,
        firstStartAsked: firstStartAsked ?? this.firstStartAsked,
        firstStartLook: firstStartLook,
        offeredLookFor: offeredLookFor ?? this.offeredLookFor,
        offeredAudienceFor: offeredAudienceFor ?? this.offeredAudienceFor,
      );

  /// This memory with [presetId] as the first start's look still to be followed up (null:
  /// settled).
  LookMemory withFirstStartLook(String? presetId) => LookMemory(
        firstStartDone: firstStartDone,
        firstStartAsked: firstStartAsked,
        firstStartLook: presetId,
        offeredLookFor: offeredLookFor,
        offeredAudienceFor: offeredAudienceFor,
      );

  @override
  bool operator ==(Object other) =>
      other is LookMemory &&
      other.firstStartDone == firstStartDone &&
      other.firstStartAsked == firstStartAsked &&
      other.firstStartLook == firstStartLook &&
      _same(other.offeredLookFor, offeredLookFor) &&
      _same(other.offeredAudienceFor, offeredAudienceFor);

  static bool _same(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  int get hashCode => Object.hash(
      firstStartDone,
      firstStartAsked,
      firstStartLook,
      Object.hashAllUnordered(offeredLookFor),
      Object.hashAllUnordered(offeredAudienceFor));

  @override
  String toString() =>
      'LookMemory(done: $firstStartDone, asked: $firstStartAsked, '
      'first look open: $firstStartLook, '
      'look offered for: $offeredLookFor, audience offered for: $offeredAudienceFor)';
}

/// Where [LookMemory] is kept. Reads never fail (anything missing or unreadable is
/// [LookMemory.fresh]); writes throw when the store is unavailable.
abstract interface class LookMemoryStore {
  Future<LookMemory> readMemory();
  Future<void> writeMemory(LookMemory memory);
}
