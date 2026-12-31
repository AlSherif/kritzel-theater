// SPDX-License-Identifier: AGPL-3.0-or-later

/// The lab switch between today's effect looks (the paper and crayon cut-outs) and the new ones
/// (lit paper, light and the materials: plan effect-looks). A stage reads it when it is built.
/// Only the comparison rig, the labs and the tests turn it on; the app never does. It goes with
/// the old looks once the new ones replace them (the plan's T5).
abstract final class EffectLooksLab {
  static bool newLooks = false;
}
