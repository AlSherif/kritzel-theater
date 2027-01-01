// SPDX-License-Identifier: AGPL-3.0-or-later

/// An icon's id: an open id named by meaning (ADR-0026; plan theme-components, Decision 5),
/// one id per meaning (`scan`, `story.create`, `figure.cut`). The ids the app uses have
/// constants in [KIcons]; an id without a constant is as valid (a later definition file may
/// draw it).
extension type const IconId(String id) {}

/// The icon ids the app uses: usability round 5's icon page folded the Material glyphs of the
/// code into 138 ids by meaning, 26 of them in tier 1 (the icons a family sees most, which get
/// one form per audience; plan audience-icons-logos), plus `search.targets`.
abstract final class KIcons {
  // tier 1
  /// Play a story.
  static const storyPlay = IconId('story.play');

  /// Create a story; make a story.
  static const storyCreate = IconId('story.create');

  /// Scan a drawing.
  static const scan = IconId('scan');

  /// Library.
  static const library = IconId('library');

  /// Settings.
  static const settings = IconId('settings');

  /// Sample show; try on stage.
  static const stage = IconId('stage');

  /// One idea, one tap; an idea.
  static const storyFromIdea = IconId('story.fromIdea');

  /// Stories tab.
  static const stories = IconId('stories');

  /// Figures tab; a figure.
  static const figures = IconId('figures');

  /// Stage sets tab; a stage set.
  static const stageSets = IconId('stageSets');

  /// Pictures tab; choose photos.
  static const pictures = IconId('pictures');

  /// Sounds tab.
  static const sounds = IconId('sounds');

  /// Filter a tab.
  static const filter = IconId('filter');

  /// Sort a tab.
  static const sort = IconId('sort');

  /// Search.
  static const search = IconId('search');

  /// Everything made from one picture.
  static const madeTogether = IconId('madeTogether');

  /// Take a photo.
  static const scanCamera = IconId('scan.camera');

  /// Turn the drawing.
  static const scanTurn = IconId('scan.turn');

  /// Cut out; edit cut-outs.
  static const figureCut = IconId('figure.cut');

  /// The AI: look, describe, write.
  static const ai = IconId('ai');

  /// One picture, one tap.
  static const storyFromPicture = IconId('story.fromPicture');

  /// A stage set, one tap.
  static const storyFromStageSet = IconId('story.fromStageSet');

  /// Build from your library.
  static const storyFromLibrary = IconId('story.fromLibrary');

  /// Play.
  static const play = IconId('play');

  /// Play again.
  static const replay = IconId('replay');

  /// Captions on or off.
  static const captions = IconId('captions');

  // tier 2: one common form
  /// Add.
  static const add = IconId('add');

  /// Close; remove.
  static const close = IconId('close');

  /// Pause the show (plan player-pause).
  static const pause = IconId('pause');

  /// Back.
  static const back = IconId('back');

  /// Next; a way.
  static const forward = IconId('forward');

  /// Up; top side; earlier.
  static const up = IconId('up');

  /// Down; later.
  static const down = IconId('down');

  /// Opens a page.
  static const chevron = IconId('chevron');

  /// Done; save.
  static const done = IconId('done');

  /// Step done; picked.
  static const doneCircle = IconId('doneCircle');

  /// Skip.
  static const skip = IconId('skip');

  /// Stop.
  static const stop = IconId('stop');

  /// More actions.
  static const more = IconId('more');

  /// About this.
  static const info = IconId('info');

  /// Help.
  static const help = IconId('help');

  /// Careful.
  static const warning = IconId('warning');

  /// Did not work.
  static const error = IconId('error');

  /// Report this.
  static const report = IconId('report');

  /// None; not allowed.
  static const none = IconId('none');

  /// Choice, on and off.
  static const radio = IconId('radio');

  /// Edit.
  static const edit = IconId('edit');

  /// Rename.
  static const rename = IconId('rename');

  /// Delete.
  static const delete = IconId('delete');

  /// Duplicate; copy.
  static const duplicate = IconId('duplicate');

  /// Save.
  static const save = IconId('save');

  /// Undo.
  static const undo = IconId('undo');

  /// Redo.
  static const redo = IconId('redo');

  /// Ask again; find again.
  static const refresh = IconId('refresh');

  /// Start over; reset.
  static const startOver = IconId('startOver');

  /// Tag.
  static const tag = IconId('tag');

  /// No tag.
  static const noTag = IconId('noTag');

  /// Pick all.
  static const selectAll = IconId('selectAll');

  /// Pick none.
  static const deselect = IconId('deselect');

  /// Take out.
  static const takeOut = IconId('takeOut');

  /// Add one.
  static const addCircle = IconId('addCircle');

  /// Delete a letter.
  static const eraseText = IconId('eraseText');

  /// Clear all filters.
  static const filterClear = IconId('filter.clear');

  /// Group by.
  static const group = IconId('group');

  /// Made from; used in.
  static const link = IconId('link');

  /// Not a figure: put it back.
  static const figureNotAFigure = IconId('figure.notAFigure');

  /// Carry on where you stopped.
  static const carryOn = IconId('carryOn');

  /// Role: fixed.
  static const roleFixed = IconId('roleFixed');

  /// Role: movable.
  static const roleMovable = IconId('roleMovable');

  /// Role: actor.
  static const roleActor = IconId('roleActor');

  /// Speaks; own voice.
  static const speaks = IconId('speaks');

  /// Does not speak.
  static const silent = IconId('silent');

  /// Seen from the front.
  static const viewFront = IconId('viewFront');

  /// Seen from the side.
  static const viewSide = IconId('viewSide');

  /// Seen from above.
  static const viewTop = IconId('viewTop');

  /// Background.
  static const background = IconId('background');

  /// Parts and mouth.
  static const parts = IconId('parts');

  /// Select.
  static const select = IconId('select');

  /// Tap the figures.
  static const tapFigures = IconId('tapFigures');

  /// Join.
  static const join = IconId('join');

  /// Separate; a new version.
  static const separate = IconId('separate');

  /// Draw around.
  static const lasso = IconId('lasso');

  /// Paint more.
  static const brush = IconId('brush');

  /// Rub out.
  static const erase = IconId('erase');

  /// New figure.
  static const figureNew = IconId('figure.new');

  /// Copy in.
  static const copyIn = IconId('copyIn');

  /// Tidy the edge.
  static const refine = IconId('refine');

  /// Scan more.
  static const scanMore = IconId('scan.more');

  /// The paper's area.
  static const scanCrop = IconId('scan.crop');

  /// To the front.
  static const toFront = IconId('toFront');

  /// To the back.
  static const toBack = IconId('toBack');

  /// Add a scene.
  static const addScene = IconId('addScene');

  /// Scenes in a row.
  static const scenes = IconId('scenes');

  /// Repeating tile.
  static const loop = IconId('loop');

  /// Paper.
  static const paper = IconId('paper');

  /// Moves.
  static const move = IconId('move');

  /// Check what the AI found.
  static const describe = IconId('describe');

  /// Draft.
  static const draft = IconId('draft');

  /// Translate.
  static const translate = IconId('translate');

  /// Versions.
  static const versions = IconId('versions');

  /// Sample.
  static const sample = IconId('sample');

  /// Surprise me.
  static const surprise = IconId('surprise');

  /// My own lines.
  static const ownLines = IconId('ownLines');

  /// Get more from the library.
  static const visitLibrary = IconId('visitLibrary');

  /// Speech.
  static const bubble = IconId('bubble');

  /// Stories for little ones.
  static const forLittle = IconId('forLittle');

  /// Stories for kids.
  static const forKids = IconId('forKids');

  /// Stories for grown-ups.
  static const forGrown = IconId('forGrown');

  /// Who the stories are for.
  static const audience = IconId('audience');

  /// Record; say it.
  static const mic = IconId('mic');

  /// Microphone off.
  static const micOff = IconId('micOff');

  /// Listen; loud.
  static const volume = IconId('volume');

  /// Quiet.
  static const mute = IconId('mute');

  /// Spoken hints.
  static const hints = IconId('hints');

  /// Uses the phone's own service.
  static const cloud = IconId('cloud');

  /// Wind.
  static const wind = IconId('wind');

  /// Shake.
  static const shake = IconId('shake');

  /// Spotlight.
  static const spotlight = IconId('spotlight');

  /// Without colour.
  static const noColour = IconId('noColour');

  /// Turn the device.
  static const turnDevice = IconId('turnDevice');

  /// Language.
  static const language = IconId('language');

  /// Stage settings.
  static const stageSettings = IconId('stageSettings');

  /// AI key.
  static const key = IconId('key');

  /// No key.
  static const keyOff = IconId('keyOff');

  /// Sends to the AI.
  static const send = IconId('send');

  /// Not connected.
  static const cloudOff = IconId('cloudOff');

  /// Connected.
  static const cloudDone = IconId('cloudDone');

  /// Credit.
  static const wallet = IconId('wallet');

  /// Daily limit.
  static const limit = IconId('limit');

  /// Privacy.
  static const privacy = IconId('privacy');

  /// Checked.
  static const checked = IconId('checked');

  /// Waiting.
  static const waiting = IconId('waiting');

  /// Write to us.
  static const mail = IconId('mail');

  /// Connect.
  static const signIn = IconId('signIn');

  /// Disconnect.
  static const unlink = IconId('unlink');

  /// Choose a model.
  static const tune = IconId('tune');

  /// Licences.
  static const licences = IconId('licences');

  /// Developer tools.
  static const developer = IconId('developer');

  /// Download.
  static const download = IconId('download');

  /// What the search reads.
  static const searchTargets = IconId('search.targets');

  /// A day: a group of things from one date.
  static const date = IconId('date');

  /// Every id above, tier 1 first.
  static const all = <IconId>[
    storyPlay,
    storyCreate,
    scan,
    library,
    settings,
    stage,
    storyFromIdea,
    stories,
    figures,
    stageSets,
    pictures,
    sounds,
    filter,
    sort,
    search,
    madeTogether,
    scanCamera,
    scanTurn,
    figureCut,
    ai,
    storyFromPicture,
    storyFromStageSet,
    storyFromLibrary,
    play,
    replay,
    captions,
    add,
    close,
    pause,
    back,
    forward,
    up,
    down,
    chevron,
    done,
    doneCircle,
    skip,
    stop,
    more,
    info,
    help,
    warning,
    error,
    report,
    none,
    radio,
    edit,
    rename,
    delete,
    duplicate,
    save,
    undo,
    redo,
    refresh,
    startOver,
    tag,
    noTag,
    selectAll,
    deselect,
    takeOut,
    addCircle,
    eraseText,
    filterClear,
    group,
    link,
    figureNotAFigure,
    carryOn,
    roleFixed,
    roleMovable,
    roleActor,
    speaks,
    silent,
    viewFront,
    viewSide,
    viewTop,
    background,
    parts,
    select,
    tapFigures,
    join,
    separate,
    lasso,
    brush,
    erase,
    figureNew,
    copyIn,
    refine,
    scanMore,
    scanCrop,
    toFront,
    toBack,
    addScene,
    scenes,
    loop,
    paper,
    move,
    describe,
    draft,
    translate,
    versions,
    sample,
    surprise,
    ownLines,
    visitLibrary,
    bubble,
    forLittle,
    forKids,
    forGrown,
    audience,
    mic,
    micOff,
    volume,
    mute,
    hints,
    cloud,
    wind,
    shake,
    spotlight,
    noColour,
    turnDevice,
    language,
    stageSettings,
    key,
    keyOff,
    send,
    cloudOff,
    cloudDone,
    wallet,
    limit,
    privacy,
    checked,
    waiting,
    mail,
    signIn,
    unlink,
    tune,
    licences,
    developer,
    download,
    searchTargets,
    date,
  ];

  /// The ids of tier 1.
  static const tier1 = <IconId>[
    storyPlay,
    storyCreate,
    scan,
    library,
    settings,
    stage,
    storyFromIdea,
    stories,
    figures,
    stageSets,
    pictures,
    sounds,
    filter,
    sort,
    search,
    madeTogether,
    scanCamera,
    scanTurn,
    figureCut,
    ai,
    storyFromPicture,
    storyFromStageSet,
    storyFromLibrary,
    play,
    replay,
    captions,
  ];
}
