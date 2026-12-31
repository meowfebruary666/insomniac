import Foundation

/// What every setting is called in the editor, and how far its slider goes.
enum Labels {
    struct Field { let label: String; let range: ClosedRange<Double>? }
    static func find(_ owner: String, _ key: String) -> Field? { all[owner]?[key] }

    private static let all: [String: [String: Field]] = {
        var out: [String: [String: Field]] = [:], owner = ""
        for line in text.split(separator: "\n") {
            if line.hasPrefix("[") { owner = String(line.dropFirst().dropLast()); continue }
            let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count >= 2 else { continue }
            let ends = parts.count > 2 ? parts[2].split(separator: " ").compactMap { Double($0) } : []
            out[owner, default: [:]][parts[0]] = Field(label: parts[1], range: ends.count == 2 && ends[0] < ends[1] ? ends[0]...ends[1] : nil)
        }
        return out
    }()
    private static let text = """
    [Trim]
    corner | corners are
    topLeft | corner, top left | 0 200
    topRight | corner, top right | 0 200
    bottomRight | corner, bottom right | 0 200
    bottomLeft | corner, bottom left | 0 200
    shape | cut into the shape of
    fill2 | second colour, for a gradient
    fillAngle | gradient angle | 0 360
    pattern | pattern
    patternColor | pattern colour
    patternSize | pattern size | 2 200
    line | border is
    sides | border on
    outer | second border, outside
    outerWidth | its width | 0 20
    outerGap | gap between the two | -20 40
    inner | third border, inside
    innerWidth | its width | 0 20
    shadowX | shadow, left or right | -80 80
    shadowY | shadow, up or down | -80 80
    shadowSharp | shadow with a hard edge
    shadowIn | shadow inside
    shadowInSize | its size | 0 120
    glow | glow
    glowSize | glow size | 0 120
    bright | brightness | 0 3
    contrast | contrast | 0 3
    colorful | colourful | 0 3
    hue | shift the colours | 0 360
    sepia | like an old photo | 0 1
    blur | blur it | 0 30
    blend | mixes with what is behind
    padTop | space inside, top | 0 120
    padRight | space inside, right | 0 120
    padBottom | space inside, bottom | 0 120
    padLeft | space inside, left | 0 120
    moveX | push left or right | -200 200
    moveY | push up or down | -200 200
    tiltX | tilt back | -80 80
    tiltY | tilt sideways | -80 80
    skew | slant | -60 60
    [Feel]
    fill | colour
    text | text and symbols
    border | border
    borderWidth | border width | 0 12
    glow | glow
    glowSize | glow size | 0 100
    corners | corners | 0 200
    size | size | 0.3 2.5
    lift | up or down | -60 60
    turn | turn | -180 180
    solid | how solid | 0 1
    [Head]
    says | it says ({widget} is its name)
    height | height | 10 80
    align | words sit
    font | font
    size | text size | 6 40
    letters | letters
    buttons | decoration
    color1 | decoration, first colour
    color2 | decoration, second colour
    color3 | decoration, third colour
    fill2 | second colour, for a gradient
    line | line under it
    lineWidth | line width | 0 10
    kind | on top of it
    below | it sits below
    fill | title bar colour
    text | title bar text
    buttonsRight | decoration on the right
    [Theme]
    name | name
    text | text
    accent | accent
    accentFromCover | accent from the song's cover
    titleFont | title font
    bodyFont | text font
    material | widgets are made of
    glass | widget colour
    radius | corners | 0 80
    buttonMaterial | buttons are made of
    buttonShape | button shape
    button | button colour
    icon | symbol colour
    border | border
    border2 | second border colour
    borderWidth | border width | 0 12
    borderSpin | border spin (seconds) | 0 30
    shadow | shadow
    shadowSize | shadow size | 0 80
    [Palette]
    name | name
    maker | made out of a picture, they are
    strength | how strong | 0 2
    darkness | background, how light | 0 3
    turned | all of them turned | -180 180
    back | background
    raised | raised
    chosen | chosen
    faded | faded
    soft | soft text
    text | text
    light | light
    bright | brightest
    red | red
    orange | orange
    yellow | yellow
    green | green
    teal | teal
    blue | blue
    purple | purple
    brown | brown
    [Effects]
    duo | only two colours | 0 1
    duoDark | the dark one
    duoLight | the light one
    snow | snow | 0 1
    rain | rain | 0 1
    weatherColor | snow and rain
    grain | film grain | 0 1
    scanlines | screen lines | 0 1
    vignette | darker corners | 0 1
    flicker | flickering lamp | 0 1
    falls | falling through the screen
    fallsText | text or emoji
    fallsColor | its colour
    fallsMany | how many | 1 300
    fallsSize | how big | 2 80
    fallsSpeed | how fast | 0.1 5
    fallsWind | wind | -3 3
    fallsFront | in front of the widgets
    warm | night light | 0 1
    bright | brightness of everything | 0.3 1.6
    contrast | contrast of everything | 0.3 2
    colorful | colours of everything | 0 3
    hue | shift every colour | 0 360
    sepia | everything like an old photo | 0 1
    invert | everything inverted
    scanSize | screen lines, size | 2 20
    [Backdrop]
    kind | show
    color | colour
    color2 | second colour
    color3 | third colour
    fromCover | colours from the song's cover
    angle | angle | 0 360
    speed | aurora speed | 0 5
    file | file
    dim | darker | 0 1
    blur | blur | 0 80
    scene | place
    seed | which one | 0 200
    lights | how many are still awake | 0 1
    zoom | zoom | 0.1 4
    placeX | picture, left to right | 0 1
    placeY | picture, top to bottom | 0 1
    flip | mirrored
    bright | brightness | 0 2
    contrast | contrast | 0 3
    colorful | colourful | 0 3
    hue | shift the colours | 0 360
    tint | colour over it
    tintHow | that colour
    pattern | pattern over it
    patternColor | pattern colour
    patternSize | pattern size | 2 200
    patternAngle | pattern angle | 0 90
    parallax | moves as you tilt the phone | 0 80
    drift | slowly zooms in and out | 0 1
    pulse | beats while music plays | 0 1
    every | next picture after (minutes, 0 is never) | 0 120
    mixed | pictures in any order
    swapSeconds | changing takes (seconds) | 0 10
    [TouchEffect]
    kind | pops up where you touch
    color | colour
    size | size | 8 160
    text | text or emoji
    many | how many at once | 1 12
    spread | how far they fly | 0 200
    seconds | lasts (seconds) | 0.1 4
    turns | each one turned a little
    rises | goes up | -120 120
    [Pose]
    at | at this part of it (%) | 0 100
    x | left or right | -600 600
    y | up or down | -600 600
    size | size | 0 4
    wide | wider | 0 3
    tall | taller | 0 3
    turn | turn | -720 720
    tiltX | tilt back | -360 360
    tiltY | tilt sideways | -360 360
    show | how solid | 0 1
    blur | blur | 0 40
    hue | shift the colours | -360 360
    bright | brighter | -1 1
    [Clip]
    name | name
    seconds | seconds | 0.05 20
    ease | goes
    origin | turns and grows around
    curve | my own curve
    [Play]
    when | when
    play | animation
    seconds | seconds | 0.05 20
    delay | wait before it (seconds) | 0 10
    times | times (0 is forever) | 0 20
    ease | goes
    back | every second time backwards
    [Surface]
    finish | made of
    fill | colour
    corners | corners | 0 200
    padding | space inside | 0 60
    border | border
    borderWidth | border width | 0 12
    shadow | shadow
    shadowSize | shadow size | 0 80
    solid | how solid | 0.1 1
    [TextLook]
    hidden | hide it
    color | colour
    font | font
    size | size | 0.3 5
    bold | bolder | -1 1
    italic | italic
    underline | underline
    spacing | letter spacing | -3 20
    letters | letters
    glow | glow
    glowSize | glow size | 0 6
    color2 | second colour, for a gradient
    angle | gradient angle | 0 360
    shine | the gradient moves (seconds) | 0 30
    outline | outline
    outlineWidth | outline width | 0 8
    hollow | only the outline
    shadow | shadow
    shadowX | shadow, left or right | -30 30
    shadowY | shadow, up or down | -30 30
    shadowBlur | shadow blur | 0 40
    line | line
    lineColor | line colour
    fill | colour behind the words
    fillCorners | its corners | 0 60
    fillSpace | its space inside | 0 40
    solid | how solid | 0 1
    tall | more space between lines | 0 40
    wide | wider | 0.3 3
    turn | turn | -180 180
    before | words before it
    after | words after it
    most | most letters (0 is any) | 0 200
    long | long words
    scroll | scrolling speed | 5 300
    [BarLook]
    style | it is
    fill | filled part
    track | empty part
    knob | knob
    thickness | bar thickness | 1 40
    knobSize | knob size | 0 50
    fill2 | second colour of the filled part
    trackThickness | empty part, thickness | 0 40
    round | round ends | 0 1
    knobShape | knob shape
    knobText | knob is a text or emoji
    border | border of the knob
    glow | glow
    pieces | how many blocks or letters | 4 120
    gap | space between them | 0 0.9
    letters | filled, end and empty letter
    [ButtonLook]
    hidden | hide it
    symbol | symbol
    color | symbol colour
    fill | button colour
    finish | made of
    shape | shape
    size | size | 0.3 4
    border | border
    borderWidth | border width | 0 12
    glow | glow
    shadow | shadow
    shadowSize | shadow size | 0 80
    words | words next to the symbol
    symbolSize | symbol size | 0.2 2.2
    thick | symbol thicker | -0.8 0.8
    solidSymbol | filled symbol
    wide | wider | 0.5 6
    [Chrome]
    plus | show the plus button
    quiet | a terminal hides the plus and the dots
    plusX | plus, left to right | 0 1
    plusY | plus, top to bottom | 0 1
    welcomeX | left to right | 0 1
    welcomeY | top to bottom | 0 1
    starter | offer the full player
    dots | show the page dots
    dotOn | this page's dot
    dotOff | other dots
    dotSize | dot size | 3 40
    dotsY | dots, top to bottom | 0 1
    dotsX | dots, left to right | 0 1
    dotGap | space between dots | 0 60
    dotLong | this page's dot is longer | 1 10
    dotStyle | they are
    dotsDown | below each other
    messageAtBottom | at the bottom
    messageX | left to right | 0 1
    messageY | away from the edge | 0 400
    editorTabs | tabs show
    overviewSize | size of each page | 80 360
    overviewNames | show their names
    pickColor | line around what you picked
    handleFill | corner handles
    handleSize | corner handle size | 14 50
    gridColor | dot grid
    messageText | text
    messageFill | tint
    messageFinish | made of
    messageSize | text size | 8 40
    messageCorners | corners | 0 60
    editorText | text
    editorAccent | accent
    editorFill | background
    editorRow | rows
    editorSize | text size | 10 26
    editorCorners | corners | 0 80
    editorFont | font
    editorOpens | opens to
    pickLine | line thickness | 0.5 10
    overviewCorners | corners | 0 60
    overviewFill | behind them
    statusBar | show the time and battery
    haptics | feel widgets click into place
    wholeScreen | use the whole screen, edge to edge
    [Look]
    material | made of
    glass | widget colour
    text | text
    accent | accent
    button | button colour
    icon | symbol colour
    font | font
    scale | everything bigger | 0.3 4
    bold | bolder | -1 1
    opacity | how solid | 0.05 1
    turn | turn | -180 180
    padding | space inside | 0 4
    radius | corners | 0 200
    border | border
    border2 | second border colour
    borderWidth | border width | 0 12
    borderSpin | border spin (seconds) | 0 30
    shadow | shadow
    shadowSize | shadow size | 0 80
    [Options]
    text | text
    align | text sits
    file | file
    fill | fill the whole frame
    oneLine | only the line being sung
    lyricsMove | the lyrics move
    lyricsSeconds | moving takes (seconds) | 0 4
    lyricsShift | lyrics sooner or later (seconds) | -10 10
    lyricsGuess | guess the timing when nobody knows it
    lyricsFill | colour the line while it is sung
    lyricsAt | the sung line sits at | 0 1
    lyricsGap | space between lines | 0 60
    lyricsBig | the sung line is bigger | 0.5 2.5
    lyricsShow | other lines, how solid | 0 1
    lyricsBlur | blur the other lines | 0 12
    lyricsTilt | lean back, like the film titles | 0 70
    lyricsFade | fade out at the ends
    list | shows
    moduleGap | space between pieces | 0 60
    islands | it is
    between | between the pieces
    long | how much of its side it takes | 0.1 1
    sits | it sits
    soundStyle | sound looks like
    soundCount | how many | 3 64
    soundGap | space between them | 0 0.9
    soundRound | round ends | 0 1
    soundHigh | how high | 0.2 3
    soundColor | colour below
    soundColor2 | colour on top
    art | drawing
    facts | what it says
    swatches | show the colours
    rows | songs are
    columns | beside each other | 1 8
    stripe | every second row
    rowLine | line between rows
    mark | the song that plays has
    markColor | its colour
    numbers | numbers in front
    artRight | covers on the right
    heading | show the heading
    rowSize | row size | 0.5 3
    rowGap | space between rows | 0 40
    rowCorners | row corners | 0 40
    highlight | chosen row or tab
    artRadius | cover corners | 0 200
    showArt | show the cover
    showFilter | show the source filter
    spin | spins like a record
    spinSeconds | one turn takes (seconds) | 0.5 60
    hole | hole in the middle | 0 45
    grooves | grooves | 0 1
    arm | arm of a record player
    pileUp | covers of the next songs behind it | 0 5
    reflect | reflection below | 0 1
    beat | beats with the music | 0 1
    day24 | 24 hours
    seconds | seconds
    date | date
    clockStyle | clock is
    timeFormat | time written like
    dateFormat | date written like
    handColor | hands or rings
    secondColor | seconds
    faceColor | clock face
    ticks | marks around it | 0 60
    handWidth | hands, width | 0.2 4
    weekStarts | weeks start on Monday
    weekNumbers | week numbers
    gaugeOf | shows
    gauge | it is
    gaugeWidth | line width | 1 60
    gaugeColor | filled part
    gaugeColor2 | second colour
    gaugeTrack | empty part
    fur | fur
    catLines | lines
    soundSpeed | how fast they dance | 0.1 4
    code | code
    gaugeText | it says ({name} and {value} are filled in)
    [Terminal]
    alone | the whole app is this terminal
    starts | it starts with
    around | space around the terminal | 0 200
    video | YouTube's picture, when only the terminal is there
    folder | opens in the folder
    prompt | prompt
    greeting | my own greeting
    myWords | my own words
    scrollback | lines to remember | 0 100000
    font | font
    size | size | 6 60
    bold | bold is this thick | 100 900
    thick | thickness | 100 900
    high | line height | 0.8 3
    spacing | space between letters | -2 12
    space | space inside | 0 100
    ink | text
    paper | background
    chosen | marked text
    accent | frames and headings
    glow | glow | 0 40
    glowColor | glow colour
    cursor | cursor is
    cursorBlink | cursor blinks
    cursorColor | cursor
    color0 | black
    color1 | red
    color2 | green
    color3 | yellow
    color4 | blue
    color5 | magenta
    color6 | cyan
    color7 | white
    color8 | grey
    color9 | light red
    color10 | light green
    color11 | light yellow
    color12 | light blue
    color13 | light magenta
    color14 | light cyan
    color15 | brightest white
    frame | boxes have
    banner | headings in big letters
    row | a song in a list
    listArt | covers in lists
    artWide | covers, how many letters wide | 6 160
    artRamp | pictures are made of, dark to light
    artInk | pictures have
    barFull | progress, played
    barEmpty | progress, to come
    barWide | progress, how many letters | 4 200
    soundLetters | sound bars are made of
    toyColor | matrix, pipes and friends: colour
    toyColor2 | second colour
    toySize | size | 4 60
    toySpeed | speed | 0.1 5
    toyText | falling letters
    toyAscii | made of letters
    toyMusic | stands still without music
    keys | keys over the keyboard (separated by spaces)
    keySize | keys, size | 9 30
    keyColor | keys, text
    keyFill | keys, behind them
    [Widget]
    kind | kind
    x | left | -40 40
    y | top | -40 40
    w | width | 0 10
    h | height | 0 10
    pinned | on every page
    edge | stuck to
    edgeGap | space around it | 0 60
    shown | shown
    floats | stays put while others tile
    share | share of the space | 0.1 5
    height | height in a tiling | 0 900
    extra | came with a desktop
    [Tile]
    kind | tiling
    gap | space between | 0 80
    margin | space at the sides | 0 300
    top | space on top | 0 300
    bottom | space below | 0 300
    ratio | how much the big one gets | 0.1 0.9
    columns | how many | 1 8
    beside | big one on the left, not on top
    masters | how many big ones | 1 6
    flipX | mirrored, left to right
    flipY | upside down
    smart | no gaps around a single widget
    cards | how far cards stick out | 4 120
    [Page]
    name | name
    drawer | keep it in a drawer
    across | place on the canvas, across | -20 20
    down | place on the canvas, down | -20 20
    extra | came with a desktop
    [Desk]
    flow | pages are
    settles | settle on the nearest page
    farthest | furthest zoom | 0.05 1
    closest | closest zoom | 1 8
    map | show the map
    mapStays | keep it there after moving
    mapX | map, left to right | 0 1
    mapY | map, top to bottom | 0 1
    mapSize | map size | 40 240
    mapWidgets | widgets on the map
    mapView | what you see, on the map
    drawerDim | darken behind drawers | 0 1
    snap | snap to every | 1 80
    grid | grid dots every | 12 120
    video | floating video size | 200 400
    glide | glide | 0 4
    mapFill | map colour
    drawerFrom | the drawer comes from
    tidied | plus and dots put away by a desktop
    [Link]
    on | on
    setting | this setting
    follows | follows
    from | at the least
    to | at the most
    color | colour at the least
    color2 | colour at the most
    among | or one of these, with a line between them
    seconds | there and back takes (seconds) | 0.2 600
    calm | how gently (seconds) | 0 20
    low | starts at (%) | 0 100
    high | is there at (%) | 0 100
    bend | early or late | 0.1 6
    steps | in this many steps (0 is smoothly) | 0 24
    [Tweak]
    setting | this setting
    becomes | becomes
    [Mood]
    on | on
    name | name
    when | while
    not | the other way round, while it is not so
    from | from (hour) | 0 24
    until | until (hour) | 0 24
    about | which
    below | less than | 0 3000
    seconds | changing takes (seconds) | 0 120
    [Motion]
    often | settings that follow something move (times a second) | 2 60
    curve | movement
    bezier | my own curve
    moveSeconds | movement takes (seconds) | 0 4
    speed | speed | 0.2 4
    pages | pages turn
    press | buttons sink to | 0.5 1.3
    wobble | wobbly widgets | 0 4
    stagger | one after another (seconds) | 0 1
    off | switch the animations off
    [Habits]
    tap | tapping a song
    youtube | search YouTube Music
    soundcloud | search SoundCloud
    uploads | songs on SoundCloud from
    otherUploads | try the artist's other uploads
    anyUpload | then anybody's upload of the same recording
    patience | wait for a song to start (seconds) | 3 60
    skipBroken | skip songs that do not play
    goOn | go on to the next song
    restartAfter | previous restarts after (seconds) | 0 60
    remember | songs to remember | 1 500
    messages | show messages
    messageSeconds | messages stay (seconds) | 1 30
    awake | keep the screen on
    [Module]
    kind | piece
    text | text
    width | length | 10 400
    format | written like
    pagesShow | pages are
    pagesOwn | my symbols: the open one, then the others
    of | shows
    gauge | it is
    [Step]
    action | do
    page | page (0 is the first) | 0 50
    amount | how much | 1 180
    name | which
    target | widget
    [Rule]
    on | on
    when | when
    hour | hour | 0 23
    minute | minute | 0 59
    about | only when the song, artist or page has
    [Bind]
    touch | when you
    extra | came with a desktop
    [TabLook]
    hidden | hide it
    name | name
    symbol | symbol
    place | place in the row | 1 12
    [Boot]
    show | while it starts, show
    seconds | for (seconds) | 0.3 20
    text | its lines
    name | its name
    art | its drawing
    page | the page
    x | left to right | 0 1
    y | top to bottom | 0 1
    align | lines start at the
    width | width | 40 400
    skips | a tap skips it
    fades | fades out in (seconds) | 0 5
    [Lock]
    after | by itself after (minutes, 0 is never) | 0 120
    playing | also while music plays
    opens | when the app opens
    with | opens with
    word | the word
    hint | it says
    wrong | when the word is wrong
    show | shows
    page | the page
    big | in big
    small | below that
    song | and the song
    x | left to right | 0 1
    y | top to bottom | 0 1
    bounce | bounces this fast | 0.1 6
    dim | darkens | 0 1
    blur | blurs | 0 80
    [Launcher]
    songs | finds songs
    actions | finds things to do
    pages | finds pages and widgets
    looks | finds colours, themes and setups
    settings | finds settings
    prompt | in front of what you type
    empty | says when nothing is typed
    symbols | show the symbols
    kinds | say what each one is
    rows | most to show | 1 20
    width | width | 160 1000
    x | left to right | 0 1
    y | top to bottom | 0 1
    below | type below the list
    dim | darken behind it | 0 1
    blur | blur behind it | 0 60
    [Popups]
    volume | for the volume
    song | for a new song
    page | for another page
    look | for other colours or a theme
    show | how full it is, as
    symbol | show the symbol
    words | show the words
    cover | show the cover of the song
    down | below each other
    seconds | stays (seconds) | 0.3 15
    x | left to right | 0 1
    y | top to bottom | 0 1
    width | width | 40 400
    symbolSize | symbol size | 6 300
    songText | says for a song
    pageText | says for a page
    lookText | says for a look
    [OwnMenu]
    name | name
    shape | it is
    columns | columns | 1 8
    atMouse | opens where the finger was
    x | left to right | 0 1
    y | top to bottom | 0 1
    size | size of each | 24 200
    gap | space between them | 0 60
    reach | ring, how wide | 30 300
    turned | ring, turned | -180 180
    middle | ring, in the middle
    symbols | show the symbols
    names | show the names
    title | title
    dim | darken behind it | 0 1
    blur | blur behind it | 0 60
    stays | stays open after a tap
    [MenuItem]
    name | name
    symbol | symbol
    [Sound]
    on | on
    when | with
    tone | sounds like
    soundFile | my file
    name | name, for buttons and gestures
    pitch | higher or lower | 0.1 6
    long | longer or shorter | 0.1 8
    loud | how loud | 0 1
    varies | a little different every time | 0 1
    [Sounds]
    on | sounds
    loud | all of them, how loud | 0 1
    [Symbols]
    thick | lines, how thick | 0.4 5
    filled | filled
    size | size | 0.4 2
    [Rename]
    name | instead of
    to | say
    [Shot]
    file | file
    """
}
