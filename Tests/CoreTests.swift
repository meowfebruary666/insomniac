import XCTest
@testable import Insomniac

final class CoreTests: XCTestCase {
    private func track(_ id: String, preview: Bool = false, duration: Double = 100) -> Track {
        Track(id: id, source: .youtube, ref: id, title: id, artist: "a", duration: duration, art: "", thumb: "", url: "", preview: preview)
    }

    func testStarterFitsEveryPhone() {
        for canvas in [CGSize(width: 375, height: 620), CGSize(width: 393, height: 759), CGSize(width: 440, height: 860)] {
            let pages = Layout.starter(in: canvas)
            XCTAssertEqual(pages.count, 2)
            for page in pages {
                let rects = page.widgets.map { $0.rect(in: canvas) }
                for (i, rect) in rects.enumerated() {
                    XCTAssertTrue(CGRect(origin: .zero, size: canvas).contains(rect), "\(page.widgets[i].kind) leaves \(canvas)")
                    for other in rects[(i + 1)...] { XCTAssertFalse(rect.insetBy(dx: 1, dy: 1).intersects(other), "\(page.widgets[i].kind) overlaps on \(canvas)") }
                }
            }
            // YouTube's player needs 200 points each way.
            let cover = pages[1].widgets.first { $0.kind == .cover }!.rect(in: canvas)
            XCTAssertGreaterThanOrEqual(min(cover.width, cover.height), 200)
        }
    }

    func testLayoutSurvivesSaving() throws {
        var layout = Layout()
        layout.pages = Layout.starter(in: CGSize(width: 393, height: 759))
        layout.pages[1].back = Backdrop(kind: .aurora)
        layout.pages[0].widgets[0].options.buttons["play"] = ButtonLook(symbol: "🐈", color: RGBA(0xff0000), size: 1.5)
        layout.pages[0].widgets[0].options.texts["title"] = TextLook(color: RGBA(0x00ff00), italic: true)
        layout.chrome.dotOn = RGBA(0x123456)
        XCTAssertEqual(Saved.layout(from: try JSONEncoder().encode(layout)), layout)
    }

    func testOldLayoutsAreFilledIn() throws {
        let id = UUID().uuidString
        let old = #"{"theme":{"radius":3},"pages":[{"id":"\#(id)","widgets":[{"kind":"cat","x":0.5,"options":{"buttons":{"play":{"size":2}},"texts":{"title":{"italic":true}}}},{"kind":"gone"}]}]}"#
        let layout = try XCTUnwrap(Saved.layout(from: Data(old.utf8)))
        XCTAssertEqual(layout.theme.radius, 3)
        XCTAssertEqual(layout.theme.titleFont, "rounded")
        XCTAssertEqual(layout.pages[0].id.uuidString, id)
        XCTAssertEqual(layout.widgets.map(\.kind), [.cat])
        XCTAssertEqual(layout.widgets[0].x, 0.5)
        XCTAssertEqual(layout.widgets[0].options.buttons["play"], ButtonLook(size: 2))
        XCTAssertEqual(layout.widgets[0].options.texts["title"], TextLook(italic: true))
        XCTAssertNil(Saved.layout(from: Data("nonsense".utf8)))
    }

    func testFilesInUseAreFound() {
        var layout = Layout()
        layout.back.file = "a.jpg"
        layout.theme.titleFont = "file:b.ttf"
        layout.pages[0].back = Backdrop(file: "c.mov")
        var text = Widget(kind: .text)
        text.options.texts["text"] = TextLook(font: "file:d.otf")
        text.options.file = "e.gif"
        layout.pages[0].widgets = [text]
        XCTAssertEqual(layout.files, ["a.jpg", "b.ttf", "c.mov", "d.otf", "e.gif"])
    }

    func testQueue() {
        var queue = PlayQueue()
        queue.play([track("1"), track("2"), track("3")], at: 1)
        XCTAssertEqual(queue.current?.track.id, "2")
        XCTAssertTrue(queue.step(1))
        XCTAssertFalse(queue.step(1))
        queue.repeating = .all
        XCTAssertTrue(queue.step(1))
        XCTAssertEqual(queue.current?.track.id, "1")
        queue.toggleShuffle()
        XCTAssertEqual(queue.current?.track.id, "1")
        XCTAssertEqual(Set(queue.entries.map(\.track.id)), ["1", "2", "3"])
        queue.toggleShuffle()
        XCTAssertEqual(queue.entries.map(\.track.id), ["1", "2", "3"])
        XCTAssertFalse(queue.add(track("1")))
        queue.remove(queue.entries[3].id)
        XCTAssertEqual(queue.entries.map(\.track.id), ["1", "2", "3"])
        var empty = PlayQueue()
        XCTAssertTrue(empty.add(track("x")))
        XCTAssertEqual(empty.current?.track.id, "x")
    }

    func testYouTubeSearch() throws {
        let json = """
        {"contents":[{"musicResponsiveListItemRenderer":{"playlistItemData":{"videoId":"abc"},"flexColumns":[
        {"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Song"}]}}},
        {"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Artist"},{"text":" • "},{"text":"Album"},{"text":" • "},{"text":"3:05"}]}}}],
        "thumbnail":{"musicThumbnailRenderer":{"thumbnail":{"thumbnails":[{"url":"https://x/y=w60-h60-l90"}]}}}}},{"musicResponsiveListItemRenderer":{}}]}
        """
        let found = Search.parseYouTube(try JSON(data: Data(json.utf8)))
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual([found[0].id, found[0].title, found[0].artist, found[0].art], ["yt:abc", "Song", "Artist", "https://x/y=w544-h544-l90"])
        XCTAssertEqual(found[0].duration, 185)
    }

    func testSoundCloudSearch() throws {
        func item(_ id: Int, _ policy: String, embed: String = "all", url: String = "https://soundcloud.com/u/t") -> String {
            #"{"id":\#(id),"title":"t","duration":30000,"policy":"\#(policy)","embeddable_by":"\#(embed)","permalink_url":"\#(url)","user":{"username":"u"}}"#
        }
        let list = [item(1, "SNIP"), item(2, "BLOCK"), item(3, "ALLOW"), item(4, "ALLOW", embed: "me"), item(5, "ALLOW", url: "javascript:alert(1)")]
        let found = Search.parseSoundCloud(try JSON(data: Data("{\"collection\":[\(list.joined(separator: ","))]}".utf8)))
        XCTAssertEqual(found.map(\.id), ["sc:3", "sc:1"])
        XCTAssertEqual(found.map(\.preview), [false, true])
        XCTAssertEqual(found[0].duration, 30)
        let key = String(repeating: "a1", count: 16)
        XCTAssertEqual(Search.clientID(in: #"x{"hydratable":"apiClient","data":{"id":"\#(key)","#), key)
    }

    func testUploadsFromFansAreTold() throws {
        func item(_ id: Int, _ title: String, _ who: String, _ more: String = "") -> String {
            #"{"id":\#(id),"title":"\#(title)","duration":30000,"policy":"ALLOW","embeddable_by":"all","permalink_url":"https://soundcloud.com/u/t","user":{"username":"\#(who)"}\#(more)}"#
        }
        let list = [item(1, "Кино - Группа крови", "somebody"), item(2, "Кино - Группа крови", "Кино"), item(3, "my own song", "somebody"),
                    item(4, "Song", "label", #","publisher_metadata":{"artist":"Singer"},"monetization_model":"AD_SUPPORTED""#), item(5, "Song", "fan", #","publisher_metadata":{"artist":"Singer"}"#)]
        let found = Search.parseSoundCloud(try JSON(data: Data("{\"collection\":[\(list.joined(separator: ","))]}".utf8)))
        XCTAssertEqual(found.map(\.by), ["somebody", nil, nil, nil, "fan"])
        XCTAssertEqual(found[4].byline, "Singer · fan")
        XCTAssertEqual(found.filter(Only.fans.fits).count, 2)
        XCTAssertEqual(found.filter(Habits.Uploads.artists.fits).count, 3)
        XCTAssertTrue(Habits.Uploads.fans.fits(track("yt:1")) == (track("yt:1").source == .youtube))
        // A library from before knew nothing of this.
        let old = #"{"id":"sc:1","source":"sc","ref":"1","title":"t","artist":"a","duration":1,"art":"","thumb":"","url":"","preview":false}"#
        XCTAssertNil(try JSONDecoder().decode(Track.self, from: Data(old.utf8)).by)
    }
    func testNextPageIsFound() throws {
        XCTAssertEqual(Search.nextYouTube(try JSON(data: Data(#"{"a":[{"b":1},{"continuations":[{"nextContinuationData":{"continuation":"abc"}}]}]}"#.utf8)).value), "abc")
        XCTAssertEqual(Search.nextYouTube(try JSON(data: Data(#"{"a":[{"continuationCommand":{"token":"xyz"}}]}"#.utf8)).value), "xyz")
        XCTAssertNil(Search.nextYouTube(["a": ["b"]]))
    }
    // MARK: Links and moods

    private func shown(_ layout: Layout, _ now: Moment) -> Layout {
        let plan = Plan(layout)
        return plan.dress(layout, plan.step(Live(), now, 0.1))
    }
    func testASettingFollowsTheMusic() {
        var layout = Layout()
        layout.pages[0].widgets = [Widget(kind: .clock)]
        layout.links = [Link(setting: "theme.radius", follows: .loud, from: 0, to: 40), Link(setting: "chrome.dots", follows: .song), Link(setting: "theme.accent", follows: .loud, color: RGBA(0xffffff), color2: RGBA(0)),
                        Link(setting: "pages.1.widgets.1.look.turn", follows: .loud, from: 0, to: 10), Link(setting: "pages.1.tile.gap", follows: .loud, from: 0, to: 10), Link(setting: "no.such", follows: .loud)]
        let now = shown(layout, Moment(loud: 0.5, position: 0.2))
        XCTAssertEqual([now.theme.radius, now.pages[0].widgets[0].look.turn, now.pages[0].tile.gap], [20, 5, 5])
        XCTAssertFalse(now.chrome.dots)
        XCTAssertEqual(Config.hex(now.theme.accent), "#808080")
        // Only what is asked for changes, and what is saved does not.
        XCTAssertEqual(now.back, layout.back)
        XCTAssertEqual(now.pages[0].widgets[0].id, layout.pages[0].widgets[0].id)
        XCTAssertEqual(layout.theme.radius, Theme().radius)
    }
    func testLinksStepBendAndChoose() {
        func part(_ change: (inout Link) -> Void, day: Double) -> Double {
            var link = Link(setting: "theme.radius", follows: .day)
            change(&link)
            return link.part(0, Moment(hour: day * 24))
        }
        XCTAssertEqual(part({ ($0.low, $0.high) = (50, 100) }, day: 0.25), 0)
        XCTAssertEqual(part({ ($0.low, $0.high) = (50, 100) }, day: 0.75), 0.5)
        XCTAssertEqual(part({ $0.steps = 2 }, day: 0.6), 0.5)
        XCTAssertEqual(part({ ($0.low, $0.high) = (100, 0) }, day: 0.25), 0.75)
        XCTAssertEqual(Link(among: "serif | mono | rounded").value(0.5, .text(nil)), .text("mono"))
    }
    func testAMoodComesAndGoes() {
        var layout = Layout()
        layout.moods = [Mood(name: "night", when: .hours, seconds: 1, changes: [Tweak(setting: "back.blur", becomes: "40"), Tweak(setting: "theme.titleFont", becomes: "\"mono\""), Tweak(setting: "theme.border", becomes: "#ff0000")])]
        let late = Moment(hour: 23.5), noon = Moment(hour: 12)
        XCTAssertEqual(shown(layout, late).back.blur, 40)
        XCTAssertEqual(shown(layout, late).theme.titleFont, "mono")
        XCTAssertEqual(shown(layout, Moment(hour: 6.9)).theme.border, RGBA(0xff0000))
        XCTAssertEqual(shown(layout, noon), layout)
        let plan = Plan(layout), day = plan.step(Live(), noon, 0.1), half = plan.step(day, late, 0.5)
        XCTAssertEqual(plan.dress(layout, half).back.blur, (40 + layout.back.blur) / 2)
        let there = plan.step(half, late, 0.6)
        XCTAssertTrue(there.differs(half))
        XCTAssertEqual(plan.step(there, late, 0.6), there)
        layout.moods[0].not = true
        XCTAssertEqual(shown(layout, noon).back.blur, 40)
    }
    func testMoodsKnowWhatIsSo() {
        func holds(_ when: While, _ about: String = "", _ now: Moment) -> Bool { Mood(name: "x", when: when, about: about).holds(now) }
        XCTAssertTrue(holds(.song, "Кино | molchat", Moment(song: "группа крови кино")))
        XCTAssertFalse(holds(.song, "", Moment(song: "anything")))
        XCTAssertTrue(holds(.page, "Find", Moment(page: "find")))
        XCTAssertTrue(holds(.called, "", Moment(called: ["x"])))
        XCTAssertFalse(holds(.youtube, "", Moment(youtube: true)))
    }
    func testOneSchemeColourTakesTheOthersAlong() {
        var layout = Layout()
        layout.theme.text = layout.palette.text
        layout.moods = [Mood(when: .paused, changes: [Tweak(setting: "palette.text", becomes: "#00ff00")])]
        XCTAssertEqual(shown(layout, Moment()).theme.text, RGBA(0x00ff00))
    }
    func testShowingItMakesAMood() {
        var before = Layout()
        before.pages[0].widgets = [Widget(kind: .clock), Widget(kind: .text)]
        var after = before
        after.theme.radius = 3
        after.pages[0].widgets[0].look.border = RGBA(0x123456)
        // The first widget goes to the end, and is still the same one.
        after.pages[0].widgets.append(Widget(kind: .cat))
        after.pages[0].widgets.append(after.pages[0].widgets.removeFirst())
        let (left, changes) = Plan.differences(before, after)
        XCTAssertEqual(Set(changes.map { $0.setting + " " + $0.becomes }), ["theme.radius 3", "pages.1.widgets.3.look.border #123456"])
        XCTAssertEqual(left.theme.radius, before.theme.radius)
        XCTAssertEqual(left.pages[0].widgets.count, 3)
        XCTAssertNil(left.pages[0].widgets[2].look.border)
    }
    func testAMovedWidgetKeepsItsLinks() {
        var before = Layout()
        before.pages[0].widgets = [Widget(kind: .clock), Widget(kind: .text), Widget(kind: .cat)]
        var after = before
        after.links = ["pages.1.widgets.1.look.turn", "pages.1.widgets.2.look.turn", "pages.1.back.blur", "theme.radius"].map { Link(setting: $0) }
        after.pages[0].widgets.append(after.pages[0].widgets.removeFirst())
        after.pages[0].widgets.removeFirst()
        XCTAssertEqual(Plan.keepPlaces(before, after).links.map(\.setting), ["pages.1.widgets.2.look.turn", "", "pages.1.back.blur", "theme.radius"])
        // Another setup keeps its own names.
        var other = Layout()
        other.links = after.links
        XCTAssertEqual(Plan.keepPlaces(before, other).links, other.links)
    }
    func testIdeasAreAboutRealSettings() {
        var layout = Layout()
        for at in Ideas.links.indices { Ideas.add(at, to: &layout) }
        layout.moods = Ideas.moods
        let paths = Set(Config.entries(layout).map(\.path)), named = layout.links.map(\.setting) + layout.moods.flatMap(\.changes).map(\.setting)
        for path in named { XCTAssertTrue(paths.contains(path) && Plan.canFollow(path), path) }
        for path in ["links.1.from", "moods.1.on", "pages.1.widgets.1.kind", ""] { XCTAssertFalse(Plan.canFollow(path), path) }
        // It survives being written down and read again.
        let again = Config.apply(Config.text(layout), to: Layout())
        XCTAssertEqual(again.problems, [])
        XCTAssertEqual(again.layout.links.map(\.setting), layout.links.map(\.setting))
        XCTAssertEqual(again.layout.moods.map(\.changes), layout.moods.map(\.changes))
    }

    func testToysBecomeTerminals() throws {
        var layout = Layout()
        layout.pages[0].widgets = [Widget(kind: .terminal)]
        var tree = try JSONSerialization.jsonObject(with: JSONEncoder().encode(layout)) as! [String: Any]
        var pages = tree["pages"] as! [[String: Any]], widgets = pages[0]["widgets"] as! [[String: Any]], options = widgets[0]["options"] as! [String: Any]
        options["terminal"] = nil
        (options["toy"], options["toySpeed"], options["toyText"]) = ("letters", 2.5, "abc")
        (widgets[0]["kind"], widgets[0]["options"]) = ("toy", options)
        pages[0]["widgets"] = widgets
        tree["pages"] = pages
        let new = try XCTUnwrap(Saved.layout(from: JSONSerialization.data(withJSONObject: tree))?.pages[0].widgets.first)
        XCTAssertEqual(new.kind, .terminal)
        XCTAssertEqual([new.options.terminal.starts, new.options.terminal.toyText], ["matrix", "abc"])
        XCTAssertEqual(new.options.terminal.toySpeed, 2.5)
        XCTAssertFalse(new.options.terminal.alone)
    }

    func testBothSourcesMix() {
        let mixed = Search.interleave([track("1"), track("2"), track("3")], [track("a"), track("b", preview: true), track("1")])
        XCTAssertEqual(mixed.map(\.id), ["1", "a", "2", "3", "b"])
    }

    private let screen = CGSize(width: 393, height: 759)
    private func starter() -> Layout {
        var layout = Layout()
        layout.pages = Layout.starter(in: screen)
        return layout
    }

    func testTilesFillThePageWithoutOverlapping() {
        for page in starter().pages {
            for kind in Tile.Kind.allCases where kind != .free {
                for count in 1...page.widgets.count {
                    let items = Array(page.widgets.prefix(count)), tile = Tile(kind: kind, columns: 2)
                    let area = Tiler.area(tile, canvas: screen, panels: [])
                    let rects = Tiler.rects(items, tile, in: area)
                    XCTAssertEqual(rects.count, count, "\(kind)")
                    for (at, item) in items.enumerated() {
                        let rect = rects[item.id]!
                        XCTAssertGreaterThan(min(rect.width, rect.height), 0)
                        XCTAssertGreaterThanOrEqual(rect.minY, area.minY - 0.01, "\(kind)")
                        XCTAssertLessThanOrEqual(rect.maxY, area.maxY + 0.01, "\(kind) \(count)")
                        if kind != .strip { XCTAssertLessThanOrEqual(rect.maxX, area.maxX + 0.01, "\(kind)") }
                        for other in items[(at + 1)...] where ![.deck, .zoom].contains(kind) && (![.single, .tabs].contains(kind) || item.tileHeight != nil || other.tileHeight != nil) {
                            XCTAssertFalse(rect.insetBy(dx: 0.1, dy: 0.1).intersects(rects[other.id]!), "\(kind) \(item.kind) \(other.kind)")
                        }
                    }
                }
            }
        }
    }

    func testPanelsTakeTheirSide() {
        var panel = Widget(kind: .panel, edge: .bottom)
        panel.set(CGRect(x: 0, y: 0, width: 393, height: 56), in: screen)
        XCTAssertEqual(panel.rect(in: screen), CGRect(x: 8, y: 695, width: 377, height: 56))
        XCTAssertEqual(Tiler.area(Tile(), canvas: screen, panels: [panel]).maxY, 683)
    }

    func testCameraKeepsThePointUnderTheFingers() {
        var camera = Camera(x: 100, y: 900, zoom: 1)
        let fingers = CGPoint(x: 40, y: 600), held = camera.onCanvas(fingers, screen)
        camera.zoom(to: 0.3, around: fingers, screen)
        let after = camera.onScreen(held, screen)
        XCTAssertEqual(after.x, 40, accuracy: 0.001)
        XCTAssertEqual(after.y, 600, accuracy: 0.001)
        let all = Camera.showing(CGRect(x: -393, y: 0, width: 1572, height: 759), screen)
        XCTAssertEqual(all.zoom, 0.25, accuracy: 0.001)
        XCTAssertEqual(all.x, 393)
    }

    func testDesktopsComeAndGo() {
        for desktop in Desktop.all {
            var layout = starter()
            layout.binds.append(Bind(touch: .shake))
            let mine = layout
            for other in Desktop.all { other.apply(to: &layout, canvas: screen) }
            desktop.apply(to: &layout, canvas: screen)
            XCTAssertTrue(layout.binds.contains { $0.touch == .shake })
            Desktop.all[0].apply(to: &layout, canvas: screen)
            XCTAssertEqual(layout.widgets, mine.widgets, desktop.id)
            XCTAssertEqual(layout.binds, mine.binds)
        }
        var empty = Layout()
        Desktop.all[2].apply(to: &empty, canvas: screen)
        XCTAssertFalse(empty.isEmpty)
    }

    private func full() -> Layout {
        var layout = starter()
        for id in ["tiles", "taskbar"] { Desktop.all.first { $0.id == id }!.apply(to: &layout, canvas: screen) }
        layout.pages[1].back = Backdrop(kind: .gradient)
        layout.pages[0].widgets[0].options.buttons["back"] = ButtonLook(symbol: "a \"b\" # c", color: RGBA(0xff0000), size: 1.5)
        layout.pages[0].widgets[0].options.texts["title"] = TextLook(color: RGBA(0x00ff00, 0.5), italic: true)
        layout.pages[0].widgets[1].options.words["liked"] = "faves = mine"
        layout.pages[0].widgets[2].binds = [Bind(touch: .swipeLeft, steps: [Step(action: .next), Step(action: .message, name: "hi\nthere")])]
        layout.rules = [Rule(when: .clock, hour: 7)]
        return layout
    }

    func testConfigReachesEverySetting() throws {
        let layout = full(), entries = Config.entries(layout)
        XCTAssertEqual(Set(entries.map(\.path)).count, entries.count)
        XCTAssertGreaterThan(entries.count, 400)
        // Whatever is saved has to have a line. Lists and ids are structure, not settings.
        func leaves(_ node: Any, _ path: String) -> [String] {
            if let all = node as? [String: Any] {
                if Set(all.keys) == ["r", "g", "b", "a"] { return [path] }
                return all.filter { $0.key != "id" }.flatMap { leaves($0.value, path.isEmpty ? $0.key : path + "." + $0.key) }
            }
            if let list = node as? [Any] { return list.enumerated().flatMap { leaves($0.element, path + ".\($0.offset + 1)") } }
            return [path]
        }
        let saved = leaves(try JSONSerialization.jsonObject(with: JSONEncoder().encode(layout)), "")
        XCTAssertEqual(Set(saved).subtracting(entries.map(\.path)), [])
        // Every one can be written back as it is shown.
        var seen = Set<String>(), small = layout
        small.pages = [layout.pages[0]]
        small.pages[0].widgets = [layout.pages[0].widgets[0], layout.pages[0].widgets.last!]
        for entry in Config.entries(small) where seen.insert(entry.key).inserted {
            let same = try XCTUnwrap(Config.set(entry, to: entry.value, in: small), entry.path)
            XCTAssertEqual(same, small, entry.path)
        }
        _ = try Config.set("theme.radius", "3", in: layout)
    }

    func testConfigTextRebuildsTheSetup() {
        let layout = full()
        for all in [true, false] {
            let text = Config.text(layout, all: all)
            XCTAssertEqual(Config.apply(text, to: layout).changed, 0)
            let copy = Config.apply(text, to: Layout())
            XCTAssertEqual(copy.problems, [], text)
            XCTAssertEqual(Config.text(copy.layout, all: true), Config.text(layout, all: true))
        }
    }

    func testConfigTakesSnippetsAndExplainsMistakes() {
        let result = Config.apply("""
        # from a friend
        [theme]
        radius = 4   # sharp
        border = #ff000080
        material = jelly
        nonsense = 3
        button = same
        [motion]
        curve = bouncy
        speed = 99999999999
        what
        """, to: starter())
        XCTAssertEqual(result.layout.theme.radius, 4)
        XCTAssertEqual(result.layout.theme.border.map(Config.hex), "#ff000080")
        XCTAssertEqual(result.layout.motion.curve, .bouncy)
        XCTAssertEqual(result.layout.motion.speed, 10_000)
        XCTAssertEqual(result.changed, 4)
        XCTAssertEqual(result.problems.map(\.line), [5, 6, 7, 11])
        XCTAssertTrue(result.problems[0].text.contains("regular"))
    }

    func testFirstVersionButtonsKeepTheirAction() throws {
        let old = #"{"pages":[{"id":"\#(UUID().uuidString)","widgets":[{"kind":"button","options":{"action":"page","page":1,"buttons":{"back":{"size":2}}}}]}]}"#
        let layout = try XCTUnwrap(Saved.layout(from: Data(old.utf8)))
        XCTAssertEqual(layout.widgets[0].options.steps.map(\.action), [.page])
        XCTAssertEqual(layout.widgets[0].options.steps[0].page, 1)
        XCTAssertEqual(layout.widgets[0].options.buttons["back"], ButtonLook(size: 2))
        XCTAssertEqual(layout.binds.map(\.touch), [.hold])
    }

    func testStandInsAreTheSameRecording() {
        func song(_ title: String, _ artist: String, _ duration: Double, preview: Bool = false) -> Track {
            Track(id: "\(title)\(artist)\(duration)", source: .soundcloud, ref: "", title: title, artist: artist, duration: duration, art: "", thumb: "", url: "", preview: preview)
        }
        let track = song("One More Time (Radio Edit)", "Daft Punk", 321)
        XCTAssertTrue(Search.isSame(song("Daft Punk - One More Time (Official Video)", "Daft Punk", 323), as: track))
        XCTAssertFalse(Search.isSame(song("One More Time", "some fan", 321), as: track))
        XCTAssertFalse(Search.isSame(song("One More Time", "Daft Punk", 400), as: track))
        XCTAssertFalse(Search.isSame(song("One More Time", "Daft Punk", 321, preview: true), as: track))
        XCTAssertFalse(Search.isSame(song("One More Time (Live)", "Daft Punk", 321), as: track))
        XCTAssertFalse(Search.isSame(song("Around the World", "Daft Punk", 321), as: track))
        // Others may help out, but only with the very same recording.
        let fan = song("Daft Punk - One More Time (Official Audio)", "some fan", 321), own = song("One More Time (Official Video)", "Daft Punk", 323)
        XCTAssertTrue(Search.isCopy(fan, of: track))
        XCTAssertFalse(Search.isCopy(song("Daft Punk - One More Time (Valmer Edit)", "some fan", 321), of: track))
        XCTAssertFalse(Search.isCopy(song("Daft Punk - One More Time", "some fan", 330), of: track))
        XCTAssertFalse(Search.isCopy(song("One More Time", "some fan", 321), of: track))
        XCTAssertEqual(Search.rank([[fan, own]], for: track, own: true, any: true).map(\.artist), ["Daft Punk", "some fan"])
        XCTAssertEqual(Search.rank([[fan, own]], for: track, own: false, any: true).map(\.artist), ["some fan"])
    }

    func testLyrics() throws {
        let lines = Lyrics.parse("[ar:x]\n[00:05.50]one\n[01:00.00][00:10.00]two")
        XCTAssertEqual(lines, [.init(at: 5.5, text: "one"), .init(at: 10, text: "two"), .init(at: 60, text: "two")])
        let lyrics = Lyrics(synced: lines)
        XCTAssertNil(lyrics.line(at: 1))
        XCTAssertEqual(lyrics.line(at: 12), 1)
        let json = try JSON(data: Data(#"[{"duration":200,"syncedLyrics":"[00:01.00]far","plainLyrics":"far"},{"duration":101,"syncedLyrics":"[00:01.00]near","plainLyrics":"near"}]"#.utf8))
        XCTAssertEqual(Lyrics.pick(json, for: track("x")).synced.first?.text, "near")
        XCTAssertEqual(Lyrics.pick(json, for: track("x", preview: true)).plain, "near")
    }

    func testLyricsWithoutTimesStillMove() {
        let lines = Lyrics.guess("[Verse]\nshort\n\na much longer line than the one before\nend", length: 200)
        XCTAssertEqual(lines.map(\.text), ["short", "a much longer line than the one before", "end"])
        XCTAssertEqual(lines[0].at, 12, accuracy: 0.01)
        XCTAssertLessThan(lines[2].at, 190)
        XCTAssertEqual(Lyrics.line(in: lines, at: lines[1].at + 1), 1)
        XCTAssertGreaterThan(lines[2].at - lines[1].at, lines[1].at - lines[0].at - 30)
        XCTAssertEqual(Lyrics.part(1, of: lines, time: lines[1].at, length: 200), 0)
        XCTAssertEqual(Lyrics.part(1, of: lines, time: 199, length: 200), 1)
        XCTAssertEqual(Lyrics.guess("", length: 100), [])
    }

    func testEveryPlaceCanBeDrawn() throws {
        for scene in Backdrop.Scene.allCases {
            for seed in [0.0, 1, 42, -3] {
                let back = Backdrop(scene: scene, seed: seed), marks = Scenery.draw(back, width: 415)
                XCTAssertGreaterThan(marks.count, 10, scene.rawValue)
                for point in marks.flatMap(\.lines).joined() { XCTAssertTrue(point.x.isFinite && point.y.isFinite) }
                XCTAssertEqual(marks.count, Scenery.draw(back, width: 415).count)
                if let folder = ProcessInfo.processInfo.environment["SCENES"], seed >= 0 {
                    var layout = Layout()
                    if seed == 1, let scheme = Schemes.all.first(where: { $0.name == ["blocks": "panelki", "stairwell": "podyezd", "carpet": "kovyor", "space": "kosmos", "poster": "plakat"][scene.rawValue] }) { layout.wear(scheme) }
                    var back = back
                    if seed == 1 { (back.color, back.color2, back.color3) = Scenery.colors(scene, layout.palette) }
                    try Scenery.svg(Scenery.draw(back, width: 415), width: 415).write(toFile: "\(folder)/\(scene.rawValue)-\(Int(seed)).svg", atomically: true, encoding: .utf8)
                }
            }
        }
    }

    func testMessagesCanBeReworded() {
        XCTAssertEqual(Notice.added.text([:], ["song": "x"]), "x added to up next")
        XCTAssertEqual(Notice.added.text(["added": ""], ["song": "x"]), "x added to up next")
        XCTAssertEqual(Notice.skipping.text(["skipping": "nope: {song} ({why}) {huh} {"], ["song": "{why}", "why": "y"]), "nope: {why} (y) {huh} {")
    }

    func testEverySettingHasWords() {
        var layout = full()
        layout.kinds["clock"] = Sort()
        layout.animations = [Clip(poses: [Pose()])]
        layout.motion.forWidgets = [Play()]
        layout.pages[0].widgets[0].options.modules = [Module()]
        layout.chrome.tabs["theme"] = TabLook()
        layout.back.pictures = [Shot()]
        let entries = Config.entries(layout)
        let bare = entries.filter { $0.label.isEmpty && !$0.path.contains(".words.") }
        for path in Set(bare.map { $0.path.split(separator: ".").suffix(2).joined(separator: ".") }).sorted() { XCTFail("no words for " + path) }
        // A slider that cannot reach what is already there would jump the moment it is touched.
        for entry in entries {
            if case .number(let now?) = entry.value, let range = entry.range { XCTAssertTrue(range.contains(now), "\(entry.path) = \(now) is outside \(range)") }
        }
    }

    func testPartsCanBeChangedOnTheirOwn() throws {
        let look = try XCTUnwrap(Config.changed(Look(), "trim.topLeft", to: .number(9)))
        XCTAssertEqual(look.trim.topLeft, 9)
        XCTAssertNil(try XCTUnwrap(Config.changed(look, "trim.topLeft", to: .number(nil))).trim.topLeft)
        XCTAssertEqual(try XCTUnwrap(Config.changed(Options(), "columns", to: .number(4.4))).columns, 4)
        XCTAssertEqual(try XCTUnwrap(Config.changed(Look(), "trim.shape", to: .choice("ticket", []))).trim.shape, .ticket)
        XCTAssertNil(Config.changed(Look(), "trim.shape", to: .choice("nonsense", [])))
    }

    func testReadyAnimations() {
        XCTAssertEqual(Clips.all.count, Clips.lines)
        XCTAssertEqual(Set(Clips.all.map(\.id)).count, Clips.lines)
        for ready in Clips.all {
            // Everything has to end up where the thing really is.
            XCTAssertEqual(ready.clip.pose(at: 1).show, 1, accuracy: 0.001, ready.id)
            if ready.sort != "loop" { XCTAssertEqual(ready.clip.pose(at: 1).y, 0, accuracy: 0.001, ready.id) }
        }
        let rise = Clips.find("rise", own: [])!
        XCTAssertEqual(Play(play: "rise").pose(rise, after: 0)?.y, 30)
        XCTAssertNil(Play(play: "rise").pose(rise, after: 0.6))
        XCTAssertEqual(Play(play: "rise").ends(rise), 0.5)
        XCTAssertNotNil(Play(when: .always, play: "rise").pose(rise, after: 600))
        XCTAssertNil(Play(when: .always, play: "rise").ends(rise))
        XCTAssertEqual(Play(when: .shows, play: "rise", delay: 1).pose(rise, after: 0.5)?.show, 0)
        XCTAssertEqual(Clips.find("rise", own: [Clip(name: "rise", seconds: 9)])?.seconds, 9)
        for set in Clips.sets {
            var motion = Motion()
            XCTAssertTrue(motion.wear(set.name))
            for play in motion.forWidgets + motion.forButtons + motion.forRows + motion.forMessages { XCTAssertNotNil(Clips.find(play.play, own: []), play.play) }
        }
        for ease in Ease.allCases {
            XCTAssertEqual(ease.at(0, own: Clip.hyprland), 0, accuracy: 0.001)
            XCTAssertEqual(ease.at(1, own: Clip.hyprland), 1, accuracy: 0.001, ease.rawValue)
        }
    }

    func testColourSchemesReachEverything() {
        XCTAssertGreaterThan(Schemes.all.count, 60)
        var layout = starter()
        layout.pages[0].widgets[0].look.text = Palette().red.faint(0.5)
        let gruvbox = Schemes.all.first { $0.name.hasPrefix("gruvbox") }!
        layout.wear(gruvbox)
        XCTAssertEqual(layout.theme.text, gruvbox.text)
        XCTAssertEqual(layout.pages[0].widgets[0].look.text, gruvbox.red.faint(0.5))
        layout.change(\.red, to: RGBA(0x123456))
        XCTAssertEqual(layout.pages[0].widgets[0].look.text, RGBA(0x123456, 0.5))
        XCTAssertEqual(layout.palette.red, RGBA(0x123456))
        XCTAssertNil(Palette(name: "x", text: "#fff"))
    }

    func testOwnThenSortThenAll() {
        var layout = Layout()
        layout.all.look.radius = 1
        layout.all.look.border = RGBA(0xff0000)
        layout.all.look.border2 = RGBA(0x00ff00)
        layout.kinds["clock"] = Sort(look: Look(radius: 2, scale: 2), text: TextLook(size: 2, italic: true))
        let clock = Look(scale: 1.5).over(layout.sort(.clock).look), cat = Look().over(layout.sort(.cat).look)
        XCTAssertEqual([clock.radius, cat.radius], [2, 1])
        XCTAssertEqual(clock.scale, 3)
        XCTAssertNotNil(clock.border2)
        XCTAssertNil(Look(border: RGBA(0x000000)).over(layout.sort(.cat).look).border2)
        XCTAssertEqual(TextLook(size: 2, bold: 1).over(layout.sort(.clock).text), TextLook(size: 4, bold: 1, italic: true))
    }

    func testEditorGroupsNameRealSettings() {
        func check(_ groups: [Groups.Group], _ part: Any, _ what: String) {
            let known = Set(Config.parts(of: part).map { String($0.path.prefix { $0 != "." }) })
            for key in groups.flatMap(\.keys) { XCTAssertTrue(known.contains(key), "\(what) has no \(key)") }
        }
        check(Groups.trim, Trim(), "trim")
        check(Groups.look, Look(), "look")
        check(Groups.text, TextLook(), "text")
        check(Groups.button, ButtonLook(), "button")
        check(Groups.bar, BarLook(), "bar")
        check(Groups.theme, Theme(), "theme")
        check(Groups.terminal, Terminal(), "terminal")
        check(Groups.effects, Effects(), "effects")
        check(Groups.app + [("elsewhere", Groups.appElsewhere.filter { !["tabs", "words"].contains($0) })], Chrome(), "app")
        for kind in Backdrop.Kind.allCases { check(Groups.back(kind), Backdrop(), "back \(kind)") }
        for kind in WidgetKind.allCases { check(kind.settings, Options(), kind.rawValue) }
        for kind in Tile.Kind.allCases { check([("tile", kind.settings)], Tile(), kind.rawValue) }
        for kind in Module.Kind.allCases { check([("piece", kind.settings)], Module(), kind.rawValue) }
    }
    func testAnimationsCanBeRenamed() {
        var layout = Layout()
        layout.animations = [Clip(name: "mine")]
        layout.motion.forButtons = [Play(play: "mine"), Play(play: "rise")]
        layout.pages[0].widgets = [Widget(kind: .text)]
        layout.pages[0].widgets[0].look.animate = [Play(play: "mine")]
        XCTAssertEqual(layout.free(clip: "mine"), "mine 2")
        XCTAssertEqual(layout.free(clip: "rise"), "rise 2")
        let new = layout.renamed(clip: "mine", to: "yours")
        XCTAssertEqual(new.animations[0].name, "yours")
        XCTAssertEqual(new.motion.forButtons.map(\.play), ["yours", "rise"])
        XCTAssertEqual(new.pages[0].widgets[0].look.animate[0].play, "yours")
    }
    func testFacts() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let noon = Date(timeIntervalSince1970: 1_767_268_800) // 1 January 2026, 12:00
        XCTAssertEqual(Facts.gone(.day, noon, calendar), 0.5, accuracy: 0.001)
        let days = Facts.month(noon, monday: true, calendar)
        XCTAssertEqual(days.count, 42)
        XCTAssertEqual(calendar.component(.day, from: days[0]), 29)
        XCTAssertEqual(Facts.words(9, 20), "twenty past nine")
        XCTAssertEqual(Facts.words(23, 58), "twelve o'clock")
        XCTAssertEqual(Facts.words(8, 45), "quarter to nine")
        XCTAssertEqual(Facts.roman(4), "IV")
        XCTAssertEqual(Facts.fill("{name}: {value}", ["name": "day", "value": "50%"]), "day: 50%")
        let colors = Palette(from: RGBA(0x3a6ea5))
        XCTAssertGreaterThan(colors.text.luminance, 0.5)
        XCTAssertLessThan(colors.back.luminance, 0.03)
        XCTAssertGreaterThan(colors.red.r, colors.red.b)
    }
    func testInk() {
        XCTAssertEqual(RGBA(0xffffff).ink, RGBA(0x141315))
        XCTAssertEqual(RGBA(0x202020).ink, RGBA(0xffffff))
    }

    func testWhatIsAroundThePages() throws {
        var layout = Layout()
        layout.menus = [OwnMenu(name: "power", shape: .ring, items: [MenuItem(name: "lock", steps: [Step(action: .lock)]), MenuItem()])]
        layout.sounds.list = [Sound(), Sound(when: .key, tone: .bell)]
        layout.symbols.swaps = [Rename(name: "play", to: "🐈")]
        layout.boot.show = .log
        layout.boot.back = Backdrop()
        layout.lock.back = Backdrop(kind: .scene)
        layout.motion.lock = [Play()]
        // What is written down makes the same again, also what was left as it always is.
        let (again, _, problems) = Config.apply(Config.text(layout), to: Layout())
        XCTAssertEqual(problems.map(\.text), [])
        XCTAssertEqual(Config.text(again, all: true), Config.text(layout, all: true))
        XCTAssertEqual([again.menus[0].items.count, again.sounds.list.count], [2, 2])
        XCTAssertNotNil(again.boot.back)
        XCTAssertEqual(Saved.layout(from: try JSONEncoder().encode(layout)), layout)
        XCTAssertEqual([layout.symbols.shown("play.fill"), layout.symbols.shown("heart")], ["🐈", "heart"])
        // Every setting has a name of its own in the editor.
        for section in ["boot", "lock", "launcher", "popups", "menus", "sounds", "symbols", "effects", "palette"] {
            let bare = Config.entries(layout).filter { $0.path.hasPrefix(section + ".") && $0.label.isEmpty }
            XCTAssertEqual(bare.map(\.path), [])
        }
        let first = layout.menus[0].spot(0), second = layout.menus[0].spot(1)
        XCTAssertEqual([first.x, first.y, second.x, second.y].map { $0.rounded() }, [0, -120, 0, 120])
        XCTAssertTrue(Lock().opens(with: "") && Lock(word: "Cat").opens(with: " cat ") && !Lock(word: "cat").opens(with: "dog"))
    }
    func testFinding() {
        func order(_ text: String, _ names: [String]) -> [String] { names.compactMap { name in Finding.fits(name, text.split(separator: " ").map(String.init)).map { ($0, name) } }.sorted { $0.0 < $1.0 }.map(\.1) }
        XCTAssertEqual(order("nord", ["snored", "go nord", "nord light", "nord", "dracula"]), ["nord", "nord light", "go nord"])
        XCTAssertEqual(order("song next", ["next song", "previous song"]), ["next song"])
    }
    func testSoundsAndColoursMadeFromNothing() {
        for tone in Tone.allCases where tone != .file {
            for (pitch, long) in [(1.0, 1.0), (6, 0.1), (0.1, 3)] {
                let samples = tone.samples(pitch: pitch, long: long)
                XCTAssertTrue(samples.allSatisfy { $0.isFinite && abs($0) <= 1 } && samples.contains { abs($0) > 0.02 }, tone.rawValue)
                // Ends quietly, so it does not click.
                XCTAssertLessThan(abs(samples.last ?? 1), 0.01)
            }
            XCTAssertEqual(tone.wave(pitch: 1, long: 1).count, 44 + tone.samples(pitch: 1, long: 1).count * 2)
        }
        for maker in Maker.allCases {
            for color in [RGBA(0x4060c0), RGBA(0xc05030), RGBA(0x808080), RGBA(0)] {
                let made = Palette(from: color, how: { var how = Palette(); how.maker = maker; return how }())
                XCTAssertGreaterThan(made.text.luminance - made.back.luminance, 0.4, maker.rawValue)
                XCTAssertEqual(made.maker, maker)
            }
        }
        XCTAssertEqual(Set(Maker.allCases.map { maker in var how = Palette(); how.maker = maker; return Palette(from: RGBA(0x4060c0), how: how).colors.map(Config.hex).joined() }).count, Maker.allCases.count)
    }

    /// The main thread of a phone has one megabyte, and everything else that runs there needs some of it too.
    func testLoadingNeedsLittleRoom() throws {
        XCTAssertLessThan(MemoryLayout<Layout>.size, 1_000)
        XCTAssertLessThan(MemoryLayout<Widget>.size, 1_000)
        var layout = Layout()
        layout.pages = Layout.starter(in: CGSize(width: 390, height: 760))
        layout.lock.big = "hello"
        let copy = layout
        layout.lock.big = "changed"
        XCTAssertEqual(copy.lock.big, "hello")
        XCTAssertNotEqual(copy, layout)
        let data = try JSONEncoder().encode(layout), done = expectation(description: "loaded")
        var found: Layout?
        let thread = Thread {
            found = Saved.layout(from: data)
            done.fulfill()
        }
        thread.stackSize = 384 * 1024
        thread.start()
        wait(for: [done], timeout: 20)
        XCTAssertEqual(found, layout)
    }
}
