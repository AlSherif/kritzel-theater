// SPDX-License-Identifier: AGPL-3.0-or-later

/// What every field of particles of this part offers its host: the light ones (`LitParticles`),
/// the paper ones (`LitPaper`), fire, trails and the magic stream. It moves only in `update`, so
/// it stands still while the show is paused, and it gives its particles back when it is gone.
abstract interface class LitField {
  /// The particles alive now, out of the stage's budget.
  int get alive;

  /// Whether it is fading out.
  bool get stopping;

  /// Stops spawning; what is alive fades out, then the field removes itself.
  void stop();
}
