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
        for round in 0..<4 {
            app.launchArguments = ["-demo", "dusk", "-page", "1", "-desktop", "strip"]
            app.launch()
            sleep(7)
            shoot("strip-again-\(round)")
            XCTAssertTrue(isOpen("playing"))
            let search = app.textFields.firstMatch
            if search.exists { XCTAssertLessThan(search.frame.maxY, -400, "round \(round) stopped halfway") }
        }
    }
}
