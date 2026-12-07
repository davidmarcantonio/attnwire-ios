import XCTest

final class LaunchTests: XCTestCase {
    @MainActor func testLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15), "Feed should be the first screen after launch")
    }
}
