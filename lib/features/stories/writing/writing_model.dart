// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `writing` of `stories`: the writer's use case ([WriteStory]) with
/// the request it writes from and its results, without the providers, for the domain code of the
/// other parts (the one-tap story; plan module-model-entries). Its whole compile closure is pure
/// Dart; `scripts/check_boundaries.py` checks that it exports only `domain/` files.
library;

export 'domain/script_author.dart' show AuthorProblem, AuthorUnsuitableAnswer;
export 'domain/story_making.dart' show StoryMaking;
export 'domain/story_request.dart'
    show
        StoryRequest,
        StoryRequestBuild,
        StoryRequestReady,
        StoryRequestTooMuch;
export 'domain/story_session.dart' show MakerInputs, briefOf;
export 'domain/write_story_use_case.dart'
    show
        StoryToWrite,
        WriteEnd,
        WriteFailed,
        WriteFailure,
        WriteStory,
        Written,
        WrittenLate;
