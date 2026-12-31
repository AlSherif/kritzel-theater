// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../domain/icon_id.dart';

/// The plain Material glyph for an id that no icon file draws (plan theme-components,
/// Decision 5: the last of three steps). The ids a family sees most are registered; any other
/// id gets [unknownGlyph].
IconData materialGlyphFor(IconId id) => _glyphs[id.id] ?? unknownGlyph;

/// Whether [id] has a glyph of its own registered.
bool hasMaterialGlyph(IconId id) => _glyphs.containsKey(id.id);

/// The glyph of an id nothing is known about.
const unknownGlyph = Icons.crop_square;

final _glyphs = <String, IconData>{
  KIcons.storyPlay.id: Icons.play_circle,
  KIcons.storyCreate.id: Icons.auto_stories,
  KIcons.scan.id: Icons.document_scanner,
  KIcons.library.id: Icons.collections,
  KIcons.settings.id: Icons.settings,
  KIcons.stage.id: Icons.theaters,
  KIcons.storyFromIdea.id: Icons.lightbulb,
  KIcons.stories.id: Icons.menu_book,
  KIcons.figures.id: Icons.emoji_people,
  KIcons.stageSets.id: Icons.landscape,
  KIcons.pictures.id: Icons.image,
  KIcons.sounds.id: Icons.music_note,
  KIcons.filter.id: Icons.filter_list,
  KIcons.sort.id: Icons.sort,
  KIcons.search.id: Icons.search,
  KIcons.searchTargets.id: Icons.arrow_drop_down,
  KIcons.date.id: Icons.event,
  KIcons.madeTogether.id: Icons.hub,
  KIcons.scanCamera.id: Icons.photo_camera,
  KIcons.scanTurn.id: Icons.rotate_right,
  KIcons.figureCut.id: Icons.content_cut,
  KIcons.ai.id: Icons.auto_awesome,
  KIcons.storyFromPicture.id: Icons.image,
  KIcons.storyFromStageSet.id: Icons.landscape,
  KIcons.storyFromLibrary.id: Icons.dashboard_customize,
  KIcons.play.id: Icons.play_arrow,
  KIcons.replay.id: Icons.replay,
  KIcons.captions.id: Icons.subtitles,
  KIcons.add.id: Icons.add,
  KIcons.close.id: Icons.close,
  KIcons.back.id: Icons.arrow_back,
  KIcons.forward.id: Icons.arrow_forward,
  KIcons.up.id: Icons.arrow_upward,
  KIcons.down.id: Icons.arrow_downward,
  KIcons.chevron.id: Icons.chevron_right,
  KIcons.done.id: Icons.check,
  KIcons.doneCircle.id: Icons.check_circle,
  KIcons.more.id: Icons.more_horiz,
  KIcons.info.id: Icons.info_outline,
  KIcons.help.id: Icons.help_outline,
  KIcons.warning.id: Icons.warning_amber,
  KIcons.error.id: Icons.error_outline,
  KIcons.edit.id: Icons.edit,
  KIcons.delete.id: Icons.delete,
  KIcons.undo.id: Icons.undo,
  KIcons.waiting.id: Icons.hourglass_empty,
  KIcons.filterClear.id: Icons.filter_list_off,
  KIcons.link.id: Icons.link,
  KIcons.carryOn.id: Icons.play_arrow,
  KIcons.mic.id: Icons.mic,
  KIcons.volume.id: Icons.volume_up,
};
