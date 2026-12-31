// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import 'theater_game_test.dart' show newGame;

/// The stage's pause (plan player-pause): the engine stops while the family holds the show,
/// and a test's own resume can't undo that.
void main() {
  test('pause stops the engine until resume; a test resume keeps it held', () {
    final game = newGame();
    expect(game.paused, isFalse);
    game.pause();
    game.pause();
    expect((game.paused, game.showPaused), (true, true));
    game.resumeEngine(); // the probe's resume after a pauseWhen
    expect(game.paused, isTrue);
    game.resume();
    expect((game.paused, game.showPaused), (false, false));
    game.resume(); // nothing to go on from
    expect(game.paused, isFalse);
  });

  test('a test pause alone is still ended by its resume', () {
    final game = newGame();
    game.pauseEngine();
    game.resumeEngine();
    expect(game.paused, isFalse);
  });
}
