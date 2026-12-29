// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

/// What uses the speaker or the microphone (plan screen-hints, Decision 3).
enum SoundUse {
  /// A spoken screen hint (part `hints`).
  hint,

  /// Dictation listens (part `dictation`).
  dictation,

  /// The record sheet records or plays a recording (part `recordings`).
  recording,

  /// A show plays in the theater.
  show,
}

/// Who holds the app's speaker and microphone right now, so a spoken hint never talks over a show
/// and is never recorded by the microphone (plan screen-hints, Decision 3).
///
/// The last [claim] wins: it takes the focus from whoever held it, and [changes] tells the
/// previous holder to stop (a hint stops at once). [SoundClaim.release] gives it back only if the
/// claim still holds it. One focus per app (`soundFocusProvider`).
final class SoundFocus {
  final _changes = StreamController<SoundClaim?>.broadcast(sync: true);
  SoundClaim? _holder;

  /// The claim holding the focus; null = nobody.
  SoundClaim? get holder => _holder;

  /// Nobody holds the focus: a quiet sound that never claims it may play (the look's sounds,
  /// plan motion-and-sound, Decision 8).
  bool get isFree => _holder == null;

  /// Every change of [holder] (the new holder, null when it was released).
  Stream<SoundClaim?> get changes => _changes.stream;

  /// Takes the focus for [use] from whoever holds it.
  SoundClaim claim(SoundUse use) {
    final claim = SoundClaim._(this, use);
    _holder = claim;
    _changes.add(claim);
    return claim;
  }

  void _release(SoundClaim claim) {
    if (!identical(_holder, claim)) return;
    _holder = null;
    _changes.add(null);
  }
}

/// A [SoundFocus.claim]: holds the focus until [release] or a later claim.
final class SoundClaim {
  SoundClaim._(this._focus, this.use);

  final SoundFocus _focus;
  final SoundUse use;

  /// This claim still holds the focus.
  bool get held => identical(_focus._holder, this);

  /// Gives the focus back; nothing happens when a later claim took it.
  void release() => _focus._release(this);

  @override
  String toString() => 'SoundClaim(${use.name}${held ? '' : ', released'})';
}
