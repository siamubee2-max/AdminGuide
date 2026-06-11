import XCTest

final class MonAdminScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    private static let outputBase =
        "/Volumes/EVO/AdminGuide/ios/AppStoreConnect/screenshots/simulator/fr-FR"

    private let tabLabels = ["Bonjour", "Scanner", "Documents"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments.append("-ScreenshotMode")
    }

    func testScreenshots_iPhone69() throws {
        try runCaptureFlow(screenshotSet: "iphone-6.9")
    }

    func testScreenshots_iPhone67() throws {
        try runCaptureFlow(screenshotSet: "iphone-6.7")
    }

    func testScreenshots_iPad13() throws {
        try runCaptureFlow(screenshotSet: "ipad-13")
    }

    private func runCaptureFlow(screenshotSet set: String) throws {
        let dir = Self.outputBase + "/" + set
        try FileManager.default.createDirectory(
            atPath: dir,
            withIntermediateDirectories: true
        )

        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(waitForMainChrome(timeout: 30), "Onglets principaux introuvables")

        try save("01-accueil", directory: dir)

        tapTab(1)
        sleep(1)
        try save("02-scanner", directory: dir)

        tapTab(2)
        sleep(1)
        try save("04-documents", directory: dir)

        let firstDoc = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Taxe foncière' OR label CONTAINS[c] 'CPAM' OR label CONTAINS[c] 'EDF'")
        ).firstMatch
        if firstDoc.waitForExistence(timeout: 5) {
            firstDoc.tap()
            sleep(1)
            try save("03-resultat", directory: dir)
            if app.buttons["Annuler"].exists {
                app.buttons["Annuler"].tap()
            } else if app.navigationBars.buttons.firstMatch.exists {
                app.navigationBars.buttons.firstMatch.tap()
            }
            sleep(1)
        }

        tapTab(0)
        sleep(1)
        let vocal = app.buttons["Mode vocal"]
        if vocal.waitForExistence(timeout: 5) {
            vocal.tap()
            sleep(1)
            try save("05-vocal", directory: dir)
        }
    }

    private func waitForMainChrome(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if app.tabBars.firstMatch.exists { return true }
            if app.buttons["Scanner"].exists { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    private func tapTab(_ index: Int) {
        guard index >= 0, index < tabLabels.count else { return }
        let label = tabLabels[index]
        let systemImageIDs = ["house.fill", "camera.fill", "folder.fill"]
        let imageID = systemImageIDs[index]

        let tabBar = app.tabBars.firstMatch
        if tabBar.waitForExistence(timeout: 3) {
            let byID = tabBar.buttons.matching(NSPredicate(format: "identifier == %@", imageID))
            if byID.count > 0 {
                byID.element(boundBy: 0).tap()
                return
            }
            let byLabel = tabBar.buttons[label]
            if byLabel.exists {
                byLabel.tap()
                return
            }
            if tabBar.buttons.count > index {
                tabBar.buttons.element(boundBy: index).tap()
                return
            }
        }

        let tabItems = app.buttons.matching(NSPredicate(format: "identifier == %@", imageID))
        if tabItems.count > 0 {
            tabItems.element(boundBy: 0).tap()
            return
        }

        let x = (Double(index) + 0.5) / Double(tabLabels.count)
        app.windows.firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.96))
            .tap()
    }

    private func save(_ name: String, directory: String) throws {
        let path = (directory as NSString).appendingPathComponent("\(name).png")
        let shot = XCUIScreen.main.screenshot()
        guard let data = shot.image.pngData() else {
            XCTFail("PNG data for \(name)")
            return
        }
        try data.write(to: URL(fileURLWithPath: path))
    }
}
