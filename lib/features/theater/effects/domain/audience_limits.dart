// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show StoryAudience;

import 'effect_variants.dart';

/// What the stage holds back for a story's audience (plan audience-setting, T3; owner,
/// 2026-12-20: effect limits "only for the smallest audience"; 2026-12-27: "only for the
/// youngest", plan story-audiences). For the little ones (`little`) the variants
/// the look definitions mark as scary (`scary: true`) play their gentle counterpart (`gentle`),
/// and a lightning flashes softer: at most [maxFlash] bright, never a snap-on flash, the sky at
/// most [maxDarkSky] dark. The other audiences play as written. Pure Dart.
final class AudienceLimits {
  const AudienceLimits({
    this.gentleVariants = false,
    this.maxFlash = 0.95,
    this.sharpFlash = true,
    this.maxDarkSky = 0.5,
  });

  /// No limit: the story plays as written (kids, big kids and teens, grown-ups).
  static const asWritten = AudienceLimits();

  /// The little ones' limits (the soft stage): the gentle variants, the spike's soft flash (0.6, the boring
  /// look's lame lightning) and a lighter storm sky.
  static const youngChildren = AudienceLimits(
      gentleVariants: true, maxFlash: 0.6, sharpFlash: false, maxDarkSky: 0.2);

  /// Whether a scary variant plays its gentle counterpart.
  final bool gentleVariants;

  /// The brightest flash (0..1).
  final double maxFlash;

  /// Whether a flash may snap on (a tenth of it rising instead of a quarter).
  final bool sharpFlash;

  /// The darkest sky before and between the flashes (0..0.5).
  final double maxDarkSky;

  /// [look] within these limits: its flash, its rise and its dark sky capped; the bolt as drawn.
  LightningLook lightning(LightningLook look) => LightningLook(
        shape: look.shape,
        flashes: look.flashes,
        flash: look.flash > maxFlash ? maxFlash : look.flash,
        sharp: look.sharp && sharpFlash,
        darkSky: look.darkSky > maxDarkSky ? maxDarkSky : look.darkSky,
        boltWidth: look.boltWidth,
        branches: look.branches,
        angleDeg: look.angleDeg,
        length: look.length,
        shake: look.shake,
        boltColour: look.boltColour,
        edgeColour: look.edgeColour,
      );
}

/// The stage's limits for a story written for [audience] (ADR-0039):
/// [AudienceLimits.youngChildren] for `little` and for an audience this version doesn't know
/// (fail closed: an id nobody knows plays as gently as the gentlest); [AudienceLimits.asWritten]
/// for `child`, `teen` and `adult`.
AudienceLimits limitsFor(StoryAudience audience) => switch (audience) {
      StoryAudience.child ||
      StoryAudience.teen ||
      StoryAudience.adult =>
        AudienceLimits.asWritten,
      StoryAudience.little || _ => AudienceLimits.youngChildren,
    };
