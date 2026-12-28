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

    func testBothSourcesMix() {
        let mixed = Search.interleave([track("1"), track("2"), track("3")], [track("a"), track("b", preview: true), track("1")])
        XCTAssertEqual(mixed.map(\.id), ["1", "a", "2", "3", "b"])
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

    func testMessagesCanBeReworded() {
        XCTAssertEqual(Notice.added.text([:], ["song": "x"]), "x added to up next")
        XCTAssertEqual(Notice.added.text(["added": ""], ["song": "x"]), "x added to up next")
        XCTAssertEqual(Notice.skipping.text(["skipping": "nope: {song} ({why}) {huh} {"], ["song": "{why}", "why": "y"]), "nope: {why} (y) {huh} {")
    }

    func testInk() {
        XCTAssertEqual(RGBA(0xffffff).ink, RGBA(0x141315))
        XCTAssertEqual(RGBA(0x202020).ink, RGBA(0xffffff))
    }
}
