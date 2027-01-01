import XCTest

/// Turns pages the way fingers do, and leaves photographs in the folder named by SHOTS.
final class SwipeTests: XCTestCase {
    private let app = XCUIApplication()

    private func open(_ desktop: String) {
        continueAfterFailure = true
        app.launchArguments = ["-demo", "tide", "-page", "0", "-desktop", desktop]
        app.launch()
        sleep(6)
    }
    private func shoot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "\(name).png"))
    }
    private func isOpen(_ page: String) -> Bool { app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", page)).firstMatch.isSelected }
    private func drag(_ from: CGVector, _ to: CGVector) {
        app.coordinate(withNormalizedOffset: from).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to), withVelocity: .fast, thenHoldForDuration: 0)
        sleep(3)
    }
    private func turn(_ desktop: String, _ from: CGVector, _ to: CGVector) {
        open(desktop)
        let search = app.textFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        let start = search.frame
        XCTAssertTrue(isOpen("find"), "\(desktop) starts on the first page")
        drag(from, to)
        shoot("swipe-\(desktop)-there")
        XCTAssertTrue(isOpen("playing"), "\(desktop) goes to the second page")
        drag(to, from)
        shoot("swipe-\(desktop)-back")
        XCTAssertTrue(isOpen("find"), "\(desktop) comes back")
        XCTAssertEqual(search.frame.minX, start.minX, accuracy: 1.5)
        XCTAssertEqual(search.frame.minY, start.minY, accuracy: 1.5)
    }

    func testSideways() { turn("tiles", CGVector(dx: 0.9, dy: 0.6), CGVector(dx: 0.15, dy: 0.6)) }
    func testUpAndDown() { turn("strip", CGVector(dx: 0.3, dy: 0.88), CGVector(dx: 0.3, dy: 0.3)) }
    /// A layout that changes while the pages are moving must not leave them halfway.
    func testManyTimes() {
        for round in 0..<8 {
            app.launchArguments = ["-demo", "dusk", "-page", "1", "-desktop", "strip"]
            app.launch()
            sleep(8)
            shoot("strip-again-\(round)")
            XCTAssertTrue(isOpen("playing"))
            let search = app.textFields.firstMatch
            if search.exists { XCTAssertLessThan(search.frame.maxY, -400, "round \(round) stopped halfway") }
        }
    }

    // MARK: - The editor

    private func edit(_ tab: String, _ more: [String] = []) {
        continueAfterFailure = true
        app.launchArguments = ["-demo", "tide", "-page", "1", "-arrange", "YES", "-tab", tab] + more
        app.launch()
        sleep(5)
    }
    /// Scrolls the editor until something is there, then taps it.
    private func press(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        // Holding still at the end keeps the list from flying past the row. Dragging back down would close the editor's sheet.
        // Beside the rows, because a finger that lands on a slider's knob moves the slider and not the list.
        for _ in 0..<20 where !(row.exists && row.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.045, dy: 0.85)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.045, dy: 0.62)), withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(row.exists, "no \(name)")
        if !row.exists { shoot("lost-\(name.prefix(12))") }
        if row.exists { row.tap() }
        sleep(1)
    }
    func testChangingColours() {
        edit("theme")
        press("colour scheme")
        shoot("edit-scheme")
        press("panelki")
        shoot("edit-scheme-on")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'panelki'")).firstMatch.isSelected)
    }
    func testChangingEveryWidget() {
        edit("theme")
        press("every widget")
        press("its frame and colours")
        shoot("edit-every-widget")
        press("outline, borders")
        shoot("edit-outline")
        XCTAssertTrue(app.sliders.firstMatch.exists)
    }
    /// A slider shows the setting, also when something else than the finger changes it.
    func testUndoMovesTheSlider() {
        edit("app", ["-watch", "YES"])
        let slider = app.sliders["plus, left to right"], undo = app.buttons["Undo"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        let start = slider.normalizedSliderPosition, frame = slider.frame, half = 18 / frame.width
        func spot(_ part: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.minX + frame.width * (half + part * (1 - 2 * half)), dy: frame.midY)) }
        spot(Double(start)).press(forDuration: 0.1, thenDragTo: spot(0.4), withVelocity: .slow, thenHoldForDuration: 0.2)
        sleep(2)
        shoot("undo-moved")
        XCTAssertEqual(slider.normalizedSliderPosition, 0.4, accuracy: 0.08)
        undo.tap()
        sleep(2)
        // Coming to rest may have been a step of its own.
        if abs(slider.normalizedSliderPosition - start) > 0.03, undo.isEnabled { undo.tap(); sleep(2) }
        shoot("undo-back")
        XCTAssertEqual(slider.normalizedSliderPosition, start, accuracy: 0.03)
    }
    /// Swiping right over a slider must not go back a page, wherever on it the finger lands.
    func testSlidersKeepTheFinger() {
        edit("theme", ["-watch", "YES"])
        press("every widget")
        press("its frame and colours")
        press("outline, borders")
        let title = app.navigationBars.firstMatch.identifier, slider = app.sliders.firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        for (from, to) in [(0.1, 0.9), (0.5, 0.95), (0.3, 0.8), (0.9, 0.1)] {
            slider.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5)).press(forDuration: 0.01, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)), withVelocity: .fast, thenHoldForDuration: 0)
            sleep(1)
            XCTAssertEqual(app.navigationBars.firstMatch.identifier, title, "swiping from \(from) to \(to) left the page")
            // Only the first of them starts on the knob.
            if from == 0.1 { XCTAssertGreaterThan(slider.normalizedSliderPosition, 0.5, "a quick swipe with the knob") }
        }
        shoot("slider-firm")
    }
    func testMakingAnAnimation() {
        edit("moves", ["-watch", "YES"])
        shoot("edit-moves")
        press("Make a new one")
        press("my animation")
        shoot("edit-animation")
        press("at 0%")
        shoot("edit-moment")
        let slider = app.sliders["left or right"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        // Away from the bottom edge, where a finger would leave the app.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.045, dy: 0.8)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.045, dy: 0.66)), withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(1)
        // Where the slider is and how far along. A busy machine sometimes gets no answer from an app that is fine, so it asks again,
        // but never quietly: the photograph shows whether a person would have seen the slider go.
        var gone: [String] = []
        func look(_ when: String) -> (part: Double, frame: CGRect)? {
            for round in 0..<8 {
                if let seen = try? slider.snapshot() {
                    // It answers with a percentage or with the setting itself, which goes from -600 to 600.
                    let said = "\(seen.value ?? "")", number = Double(said.filter { $0.isNumber || ".-".contains($0) })
                    if let number { return (said.contains("%") ? number / 100 : (number + 600) / 1200, seen.frame) }
                    return (Double(slider.normalizedSliderPosition), seen.frame)
                }
                shoot("slider-gone-\(gone.count)")
                gone.append("\(when), look \(round + 1)")
                sleep(1)
            }
            return nil
        }
        // By hand, ten times to and fro, each time from where the knob is, so that one missed drag shows up as one.
        var missed: [String] = [], times: [String] = []
        for to in [0.7, 0.4, 0.8, 0.3, 0.65, 0.2, 0.75, 0.45, 0.85, 0.5] {
            guard let before = look("before \(to)") else {
                XCTFail("the slider is gone before going to \(to), after missing \(missed). App state \(app.state.rawValue), pages \(app.navigationBars.allElementsBoundByIndex.map(\.identifier)), sliders \(app.sliders.allElementsBoundByIndex.map(\.label))")
                return
            }
            let half = 18 / before.frame.width, knob = half + before.part * (1 - 2 * half), corner = app.coordinate(withNormalizedOffset: .zero)
            func spot(_ part: Double) -> XCUICoordinate { corner.withOffset(CGVector(dx: before.frame.minX + before.frame.width * part, dy: before.frame.midY)) }
            times.append("\(Date.now.formatted(.iso8601.time(includingFractionalSeconds: true))) from \(before.part) to \(to)")
            spot(knob).press(forDuration: 0.1, thenDragTo: spot(to), withVelocity: .slow, thenHoldForDuration: 0.2)
            sleep(1)
            guard let after = look("after \(to)") else { XCTFail("the slider is gone after going to \(to)"); return }
            if abs(after.part - before.part) < 0.02 { missed.append("\(before.part) to \(to)") }
        }
        try? "looked away \(gone)\nmissed \(missed)\n\(times.joined(separator: "\n"))".write(to: URL(filePath: ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()).appending(path: "slider.txt"), atomically: true, encoding: .utf8)
        // Once is a slow machine. More often than that is something to look into.
        XCTAssertLessThan(gone.count, 3, "\(gone)")
        XCTAssertEqual(missed, [], "drags that did not move the slider")
        shoot("edit-moment-moved")
    }
}
