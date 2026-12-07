import UIKit
import XCTest

/// The Accent picker menu must show each colour's own dot, not every dot in the current tint
/// (bug on TestFlight build 2612012349: menus re-tint template images).
final class AccentMenuTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    @MainActor func testAccentMenuDotsShowTheirOwnColours() throws {
        try check(darkMode: false)
    }

    @MainActor func testAccentMenuDotsShowTheirOwnColoursInDarkMode() throws {
        try check(darkMode: true)
    }

    @MainActor private func check(darkMode: Bool) throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestStubAPI"] + (darkMode ? ["-UITestDarkMode"] : [])
        app.launch()
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 15))
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))

        let picker = app.buttons["Accent"].firstMatch
        XCTAssertTrue(Self.scroll(to: picker, below: app.navigationBars["Settings"]), "Accent picker not found")
        picker.tap()

        let ocean = app.buttons["Ocean"].firstMatch
        XCTAssertTrue(ocean.waitForExistence(timeout: 5), "Accent menu didn't open")
        sleep(1)  // let the menu finish animating before sampling pixels
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = darkMode ? "accent-menu-dark" : "accent-menu"
        attachment.lifetime = .keepAlways
        add(attachment)

        // Expected hue ranges (degrees) of each dot; every row must show its own colour.
        let expected: [(String, ClosedRange<CGFloat>)] = [
            ("Wire Green", 140...160), ("Attention Purple", 245...285), ("Signal Yellow", 30...55),
            ("Ocean", 195...225), ("Mint", 162...180), ("Coral", 0...15),
        ]
        for (name, range) in expected {
            let row = app.buttons[name].firstMatch
            XCTAssertTrue(row.exists, "\(name) missing from the menu")
            guard let hue = Self.mostSaturatedHue(in: shot.image, rect: row.frame) else {
                XCTFail("No coloured dot found in the \(name) row"); continue
            }
            XCTAssertTrue(range.contains(hue), "\(name) dot hue is \(Int(hue))°, expected \(range)")
        }
    }

    /// Scrolls the list under `bar` in short drags (no momentum) until `element` is hittable, down first, then back up.
    /// A full `swipeUp()` flings the iPad Settings sheet past the Accent row in one go, which made this test flaky there.
    @MainActor static func scroll(to element: XCUIElement, below bar: XCUIElement) -> Bool {
        let top = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
        let near = top.withOffset(CGVector(dx: 0, dy: 80)), far = top.withOffset(CGVector(dx: 0, dy: 240))
        for (from, to) in [(far, near), (near, far)] {
            for _ in 0..<15 {
                if element.exists && element.isHittable { return true }
                from.press(forDuration: 0.05, thenDragTo: to)
            }
        }
        return element.exists && element.isHittable
    }

    /// Hue of the most saturated pixel along the vertical middle of the row's leading third (the dot; the checkmark
    /// and text are grey). The trailing side is skipped: controls behind the translucent menu show through there.
    static func mostSaturatedHue(in image: UIImage, rect: CGRect) -> CGFloat? {
        guard let cg = image.cgImage else { return nil }
        let scale = CGFloat(cg.width) / image.size.width
        let y = Int((rect.midY * scale).rounded())
        let x0 = max(0, Int(rect.minX * scale)), x1 = min(cg.width - 1, Int((rect.minX + rect.width / 3) * scale))
        guard y >= 0, y < cg.height, x0 < x1 else { return nil }

        // Draw the one pixel row into a known RGBA buffer.
        let width = x1 - x0
        var pixels = [UInt8](repeating: 0, count: width * 4)
        guard let crop = cg.cropping(to: CGRect(x: x0, y: y, width: width, height: 1)),
              let ctx = CGContext(data: &pixels, width: width, height: 1, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: 1))

        var best: (sat: CGFloat, hue: CGFloat)?
        for i in 0..<width {
            let c = UIColor(red: CGFloat(pixels[i * 4]) / 255, green: CGFloat(pixels[i * 4 + 1]) / 255,
                            blue: CGFloat(pixels[i * 4 + 2]) / 255, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            if s > 0.35, b > 0.25, s > (best?.sat ?? 0) { best = (s, h * 360) }
        }
        return best?.hue
    }
}
