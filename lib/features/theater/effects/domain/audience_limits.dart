// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart'
    show StoryAudience;

import 'effect_variants.dart';

/// What the stage holds back for a story's audience (plan audience-setting, T3; owner,
/// 2026-12-20: effect limits "only for the smallest audience"). For young children the variants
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

  /// No limit: the story plays as written (older children and teens, grown-ups).
  static const asWritten = AudienceLimits();

  /// The young children's limits: the gentle variants, the spike's soft flash (0.6, the boring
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

/// The stage's limits for a story written for [audience]: [AudienceLimits.youngChildren] for
/// `child` and for an audience this version doesn't know (the safe side, as the AI gateway reads
/// an unknown setting); [AudienceLimits.asWritten] for `teen` and `adult`.
AudienceLimits limitsFor(StoryAudience audience) =>
    audience == StoryAudience.teen || audience == StoryAudience.adult
        ? AudienceLimits.asWritten
        : AudienceLimits.youngChildren;
