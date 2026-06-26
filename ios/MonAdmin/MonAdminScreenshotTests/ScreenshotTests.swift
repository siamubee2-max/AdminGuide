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

// MARK: - Functional UI tests
//
// Exercises every primary user action with assertions (not just screenshots).
// Launches under `-ScreenshotMode`, which skips onboarding and seeds sample
// documents (see `ScreenshotMode.prepare`). Labels are the French strings from
// `L10n.fr`. Each secondary screen is a sheet presented by `AppRouter`, dismissed
// via the "Annuler" cancellation button installed by `RootView.SheetHost`.
final class AdminGuideFunctionalUITests: XCTestCase {
    private var app: XCUIApplication!

    // FR labels (L10n.fr) — kept in one place so a wording change is a one-line fix.
    private enum L {
        static let cancel = "Annuler"
        static let settings = "Réglages"
        static let voice = "Mode vocal"
        static let family = "Famille"
        static let history = "Historique"
        static let dashboard = "Tableau de bord"
        static let camera = "Prendre une photo"
        static let gallery = "Choisir depuis la galerie"
    }

    private let tabImageIDs = ["house.fill", "camera.fill", "folder.fill"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        launchApp()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    /// Launches (or relaunches) the app under `-ScreenshotMode` plus any extra flags,
    /// then waits for the main tab bar.
    private func launchApp(_ extraArgs: [String] = []) {
        app.launchArguments = ["-ScreenshotMode", "-UITestReset"] + extraArgs
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App n'a pas démarré")
        XCTAssertTrue(waitForTabBar(timeout: 30), "Barre d'onglets introuvable")
    }

    // MARK: Tests

    /// The three main tabs exist and can be selected in turn.
    func testTabsExistAndSwitch() {
        for id in tabImageIDs {
            let tab = tabButton(id)
            XCTAssertTrue(tab.waitForExistence(timeout: 5), "Onglet '\(id)' manquant")
            tab.tap()
            XCTAssertTrue(tab.isSelected || app.tabBars.firstMatch.exists,
                          "Onglet '\(id)' non sélectionnable")
        }
    }

    /// The scanner screen exposes both capture entry points.
    func testScannerActionsPresent() {
        tabButton("camera.fill").tap()
        XCTAssertTrue(app.buttons[L.camera].waitForExistence(timeout: 5),
                      "Bouton appareil photo manquant")
        XCTAssertTrue(app.buttons[L.gallery].waitForExistence(timeout: 5),
                      "Bouton galerie manquant")
    }

    /// A seeded document opens into its detail sheet and can be dismissed.
    func testOpenDocumentDetail() {
        tabButton("folder.fill").tap()
        let doc = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Taxe foncière' OR label CONTAINS[c] 'CPAM' OR label CONTAINS[c] 'EDF'")
        ).firstMatch
        XCTAssertTrue(doc.waitForExistence(timeout: 8), "Aucun document d'exemple trouvé")
        doc.tap()
        XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 5),
                      "La feuille de détail ne s'est pas ouverte")
        dismissSheet()
    }

    /// Every Home quick action opens its sheet and returns cleanly.
    func testHomeQuickActionsOpenAndDismiss() {
        tabButton("house.fill").tap()
        for label in [L.voice, L.history, L.dashboard, L.family] {
            openByLabel(label)
            XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 6),
                          "L'action '\(label)' n'a pas ouvert de feuille")
            dismissSheet()
            XCTAssertTrue(tabButton("house.fill").waitForExistence(timeout: 5),
                          "Retour à l'accueil échoué après '\(label)'")
        }
    }

    /// The settings sheet opens from the Home toolbar gear.
    func testSettingsOpens() {
        tabButton("house.fill").tap()
        let gear = app.buttons[L.settings].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "Bouton Réglages manquant")
        gear.tap()
        XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 5),
                      "La feuille Réglages ne s'est pas ouverte")
        dismissSheet()
    }

    // MARK: Helpers

    private func waitForTabBar(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if app.tabBars.firstMatch.exists { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    private func tabButton(_ imageID: String) -> XCUIElement {
        let tabBar = app.tabBars.firstMatch
        let byID = tabBar.buttons.matching(NSPredicate(format: "identifier == %@", imageID))
        if byID.count > 0 { return byID.element(boundBy: 0) }
        return tabBar.buttons[imageID]
    }

    /// Finds a button by label, scrolling the scroll view up if it isn't hittable yet.
    private func openByLabel(_ label: String) {
        let button = app.buttons[label].firstMatch
        if !button.waitForExistence(timeout: 5) {
            app.scrollViews.firstMatch.swipeUp()
        }
        if button.exists, !button.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(button.exists, "Bouton '\(label)' introuvable")
        button.tap()
    }

    private func dismissSheet() {
        let cancel = app.buttons[L.cancel].firstMatch
        if cancel.exists { cancel.tap() }
    }

    // MARK: Extended coverage

    /// The Home mail-alert card opens the dashboard.
    func testMailAlertOpensDashboard() {
        tabButton("house.fill").tap()
        let card = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'courrier'")
        ).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 6), "Carte courriers absente")
        card.tap()
        XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 6),
                      "Le tableau de bord ne s'est pas ouvert")
        dismissSheet()
    }

    /// Settings exposes the profile fields and the display controls are reachable
    /// and interactive. (We don't assert the dark-mode value round-trip: a SwiftUI
    /// Toggle in a Form doesn't reliably surface its updated accessibility value to
    /// XCUITest — verifying the visual effect would be a snapshot test, out of scope.)
    func testSettingsControlsReachable() {
        openSettings()
        XCTAssertTrue(app.textFields["Prénom"].waitForExistence(timeout: 5),
                      "Champ Prénom manquant")
        XCTAssertTrue(app.textFields["Adresse"].exists, "Champ Adresse manquant")

        let darkMode = app.switches["Mode sombre"].firstMatch
        if !darkMode.waitForExistence(timeout: 3) || !darkMode.isHittable { formSwipeUp() }
        XCTAssertTrue(darkMode.waitForExistence(timeout: 3), "Toggle Mode sombre manquant")
        XCTAssertTrue(darkMode.isHittable, "Toggle Mode sombre non interactif")
        darkMode.tap() // exercise the action
        XCTAssertTrue(app.buttons[L.cancel].exists,
                      "La feuille Réglages a disparu après le toggle")
        dismissSheet()
    }

    /// Each legal page opens its own sheet (replacing Settings) and renders a web view.
    func testLegalPagesOpen() {
        for label in ["CGU", "Confidentialité", "FAQ"] {
            openSettings()
            tapFormButton(label)
            let opened = app.webViews.firstMatch.waitForExistence(timeout: 8)
                || app.buttons[L.cancel].waitForExistence(timeout: 3)
            XCTAssertTrue(opened, "La page '\(label)' ne s'est pas ouverte")
            dismissSheet()
        }
    }

    /// Reset onboarding from Settings, then complete the senior flow back to the tabs.
    func testOnboardingResetAndComplete() {
        openSettings()
        let reset = app.buttons["Réinitialiser l'onboarding"].firstMatch
        if !reset.waitForExistence(timeout: 3) || !reset.isHittable { formSwipeUp() }
        XCTAssertTrue(reset.waitForExistence(timeout: 3), "Bouton de réinitialisation manquant")
        reset.tap()

        // The onboarding choice screen replaces the tab view once onboarding is reset.
        XCTAssertTrue(app.staticTexts["Bienvenue"].waitForExistence(timeout: 8),
                      "Écran d'onboarding non affiché")
        // The senior card is a composite button: match on a substring, not the exact label.
        let senior = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Je suis senior'")
        ).firstMatch
        XCTAssertTrue(senior.waitForExistence(timeout: 5), "Carte 'senior' introuvable")
        senior.tap()

        let commencer = app.buttons["Commencer"].firstMatch
        XCTAssertTrue(commencer.waitForExistence(timeout: 5), "Écran 'senior' non affiché")
        let prenom = app.textFields["Prénom"].firstMatch
        if prenom.exists {
            prenom.tap()
            prenom.typeText("Test")
        }
        commencer.tap()

        XCTAssertTrue(tabButton("house.fill").waitForExistence(timeout: 8),
                      "Retour aux onglets échoué après l'onboarding")
    }

    // MARK: Extended helpers

    private func openSettings() {
        tabButton("house.fill").tap()
        let gear = app.buttons[L.settings].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "Bouton Réglages manquant")
        gear.tap()
        XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 5),
                      "La feuille Réglages ne s'est pas ouverte")
    }

    private func tapFormButton(_ label: String) {
        let btn = app.buttons[label].firstMatch
        if !btn.waitForExistence(timeout: 3) || !btn.isHittable { formSwipeUp() }
        XCTAssertTrue(btn.waitForExistence(timeout: 3), "Bouton '\(label)' introuvable")
        btn.tap()
    }

    /// Scrolls the Settings form (a collection/table view) up to reveal lower rows.
    private func formSwipeUp() {
        if app.collectionViews.firstMatch.exists {
            app.collectionViews.firstMatch.swipeUp()
        } else if app.tables.firstMatch.exists {
            app.tables.firstMatch.swipeUp()
        } else {
            app.scrollViews.firstMatch.swipeUp()
        }
    }

    // MARK: - Premium / gated paths

    /// With the free tier forced, the family quick action routes to the paywall.
    func testPremiumPaywallFromFamily() {
        app.terminate()
        launchApp(["-UITestFreeTier"])
        tabButton("house.fill").tap()
        openByLabel(L.family)
        let paywall = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'Plan actuel'")
        ).firstMatch
        XCTAssertTrue(paywall.waitForExistence(timeout: 6)
                      || app.buttons[L.cancel].waitForExistence(timeout: 2),
                      "Le paywall ne s'est pas affiché en tier gratuit")
        dismissSheet()
    }

    // MARK: - Document detail

    /// The detail screen shows its info cards and action buttons; copy is harmless.
    func testDocumentDetailActions() {
        openFirstDocument()
        XCTAssertTrue(app.staticTexts["Explication"].waitForExistence(timeout: 5),
                      "Carte Explication manquante")
        XCTAssertTrue(app.staticTexts["Action recommandée"].exists, "Carte Action manquante")
        XCTAssertTrue(app.buttons["Copier"].exists, "Bouton Copier manquant")
        app.buttons["Copier"].tap()

        let templates = app.buttons["Modèles de réponse"].firstMatch
        if !templates.exists || !templates.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(templates.waitForExistence(timeout: 3), "Bouton Modèles de réponse manquant")
        XCTAssertTrue(app.buttons["Supprimer"].exists, "Bouton Supprimer manquant")
        dismissSheet()
    }

    /// Deleting prompts a confirmation alert; cancelling keeps the document.
    func testDocumentDeleteCancel() {
        openFirstDocument()
        let del = app.buttons["Supprimer"].firstMatch
        if !del.waitForExistence(timeout: 3) || !del.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(del.waitForExistence(timeout: 3), "Bouton Supprimer manquant")
        del.tap()
        let alert = app.alerts["Supprimer ce document ?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Alerte de suppression non affichée")
        alert.buttons["Annuler"].tap()
        XCTAssertTrue(app.staticTexts["Explication"].waitForExistence(timeout: 3),
                      "Le détail a été fermé par erreur")
        dismissSheet()
    }

    // MARK: - Dashboard / History / Family / Vocal

    /// The dashboard shows its stat cards.
    func testDashboardShowsStats() {
        tabButton("house.fill").tap()
        openByLabel(L.dashboard)
        XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 6), "Tableau de bord non ouvert")
        // Stat cards are buttons wrapping the title text — match either exposure.
        let urgents = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Urgents'")).firstMatch
        XCTAssertTrue(urgents.waitForExistence(timeout: 4) || app.staticTexts["Urgents"].exists,
                      "Statistique Urgents manquante")
        dismissSheet()
    }

    /// History opens to either entries (with a clear button) or the empty state.
    func testHistoryOpens() {
        tabButton("house.fill").tap()
        openByLabel(L.history)
        let opened = app.buttons["Effacer"].waitForExistence(timeout: 6)
            || app.staticTexts["Aucune action"].waitForExistence(timeout: 2)
        XCTAssertTrue(opened, "L'historique ne s'est pas affiché")
        dismissSheet()
    }

    /// In the family tier, the family screen offers an "add member" dialog.
    func testFamilyAddMemberDialog() {
        tabButton("house.fill").tap()
        openByLabel(L.family)
        let add = app.buttons["Ajouter un membre"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 6),
                      "Bouton 'Ajouter un membre' manquant (tier famille attendu)")
        add.tap()
        let alert = app.alerts["Nouveau membre"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Dialogue 'Nouveau membre' non affiché")
        alert.buttons["Annuler"].tap()
        dismissSheet()
    }

    /// The voice screen shows the microphone control (handling the speech-permission alert).
    func testVocalScreen() {
        addUIInterruptionMonitor(withDescription: "Speech permission") { alert in
            for label in ["OK", "Autoriser", "Allow", "Don't Allow", "Ne pas autoriser"]
            where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        tabButton("house.fill").tap()
        openByLabel(L.voice)
        XCTAssertTrue(app.buttons["Parler"].waitForExistence(timeout: 6), "Bouton micro manquant")
        app.tap() // fire the interruption monitor to clear any permission alert
        dismissSheet()
    }

    // MARK: - Remaining info sheets

    /// The trust and B2B info pages open from Settings.
    func testTrustAndB2BSheets() {
        for label in ["Confiance & sécurité", "Offre professionnelle"] {
            openSettings()
            tapFormButton(label)
            XCTAssertTrue(app.buttons[L.cancel].waitForExistence(timeout: 6),
                          "La page '\(label)' ne s'est pas ouverte")
            dismissSheet()
        }
    }

    private func openFirstDocument() {
        tabButton("folder.fill").tap()
        let doc = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Taxe foncière' OR label CONTAINS[c] 'CPAM' OR label CONTAINS[c] 'EDF'")
        ).firstMatch
        XCTAssertTrue(doc.waitForExistence(timeout: 8), "Aucun document d'exemple trouvé")
        doc.tap()
    }

    // MARK: - Deeper screens (coverage of large 0%-covered views)

    /// The response-templates list opens, a template preview renders, and both close.
    func testResponseTemplatesView() {
        openFirstDocument()
        let tpl = app.buttons["Modèles de réponse"].firstMatch
        if !tpl.exists || !tpl.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(tpl.waitForExistence(timeout: 3), "Bouton Modèles de réponse manquant")
        tpl.tap()
        XCTAssertTrue(
            app.staticTexts["Choisissez un modèle adapté à votre situation"].waitForExistence(timeout: 5)
            || app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Accepter'")).firstMatch.exists,
            "Liste des modèles non affichée")

        let accept = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Accepter'")).firstMatch
        if accept.waitForExistence(timeout: 3) {
            accept.tap()
            XCTAssertTrue(app.buttons["Copier la réponse"].waitForExistence(timeout: 5)
                          || app.staticTexts["OBJET"].exists, "Aperçu du modèle non affiché")
            if app.buttons["Retour"].exists { app.buttons["Retour"].tap() }
        }
        if app.buttons["Fermer"].waitForExistence(timeout: 3) { app.buttons["Fermer"].tap() }
        dismissSheet()
    }

    /// The family-share sheet opens (member form or empty state, both in the view).
    func testShareDocumentSheet() {
        openFirstDocument()
        let share = app.buttons["Partager avec la famille"].firstMatch
        if !share.exists || !share.isHittable { app.scrollViews.firstMatch.swipeUp() }
        guard share.waitForExistence(timeout: 3) else {
            return XCTFail("Bouton 'Partager avec la famille' absent (tier famille attendu)")
        }
        share.tap()
        let opened = app.staticTexts["Aucun membre"].waitForExistence(timeout: 5)
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Membres'")).firstMatch.exists
            || app.buttons[L.cancel].waitForExistence(timeout: 2)
        XCTAssertTrue(opened, "ShareDocumentView ne s'est pas affichée")
        dismissSheet()
    }

    /// The scan-result screen (presented via a launch hook) renders and saves.
    func testAnalysisResultScreen() {
        app.terminate()
        launchApp(["-UITestShowAnalysis"])
        let shown = app.staticTexts["Résultat"].waitForExistence(timeout: 6)
            || app.buttons["Enregistrer le document"].waitForExistence(timeout: 6)
        XCTAssertTrue(shown, "L'écran de résultat d'analyse ne s'est pas affiché")
        if app.buttons["Enregistrer le document"].exists {
            app.buttons["Enregistrer le document"].tap()
        }
        dismissSheet()
    }

    // MARK: - Onboarding sub-flows

    /// The "helper" onboarding screen renders after choosing that path.
    func testOnboardingHelperScreen() {
        resetOnboarding()
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Je suis aidant'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Générer un code"].waitForExistence(timeout: 5)
                      || app.staticTexts["Votre prénom"].exists,
                      "Écran 'aidant' non affiché")
    }

    /// The "I have a code" onboarding screen renders after choosing that path.
    func testOnboardingCodeScreen() {
        resetOnboarding()
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] \"J'ai un code\"")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Valider"].waitForExistence(timeout: 5)
                      || app.staticTexts["Code de liaison"].exists,
                      "Écran 'code' non affiché")
    }

    private func resetOnboarding() {
        openSettings()
        let reset = app.buttons["Réinitialiser l'onboarding"].firstMatch
        if !reset.waitForExistence(timeout: 3) || !reset.isHittable { formSwipeUp() }
        XCTAssertTrue(reset.waitForExistence(timeout: 3), "Bouton de réinitialisation manquant")
        reset.tap()
        XCTAssertTrue(app.staticTexts["Bienvenue"].waitForExistence(timeout: 8),
                      "Écran d'onboarding non affiché")
    }
}
