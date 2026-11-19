import XCTest

/// Vérification visuelle des composants touchés par les correctifs
/// d'accessibilité : badge d'urgence et boutons `.bordered`, réellement rendus
/// par SwiftUI dans la fiche d'un document.
///
/// Les tests unitaires (`ContrastTests`) garantissent le *calcul* du contraste ;
/// eux ne garantissent pas que SwiftUI peint bien ce que le calcul suppose.
/// C'est le contrôle humain : les PNG sont ouverts et regardés.
///
/// Les captures vont dans `/tmp/adminguide-visual` : chemin fixe, car XCUITest
/// purge les variables d'environnement du processus de test, qui ne peut donc
/// pas recevoir de dossier cible par `ADMIN_GUIDE_SHOTS`. Le dossier vit hors
/// du dépôt et les PNG sont déplacés/renommés par l'appelant après chaque
/// configuration (mode clair, sombre, taille de texte agrandie).
final class VisualChecksUITests: XCTestCase {
    private var app: XCUIApplication!

    private let shotsDir = "/tmp/adminguide-visual"

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(atPath: shotsDir, withIntermediateDirectories: true)
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    /// Ouvre la fiche d'un document d'exemple et capture l'écran.
    func testDocumentDetailCapture() throws {
        app.launchArguments = ["-ScreenshotMode", "-UITestReset"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App n'a pas démarré")

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 30), "Barre d'onglets introuvable")

        let documentsTab = tabBar.buttons.matching(
            NSPredicate(format: "identifier == %@", "folder.fill")
        ).firstMatch
        XCTAssertTrue(documentsTab.waitForExistence(timeout: 5), "Onglet Documents introuvable")
        documentsTab.tap()

        let doc = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Taxe foncière' OR label CONTAINS[c] 'CPAM' OR label CONTAINS[c] 'EDF'")
        ).firstMatch
        XCTAssertTrue(doc.waitForExistence(timeout: 8), "Aucun document d'exemple trouvé")
        doc.tap()

        let cancel = app.buttons["Annuler"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 8), "La fiche de détail ne s'est pas ouverte")

        // Laisse la feuille se poser et les animations se terminer.
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        capture("fiche-document")

        // Le badge d'urgence porte un libellé combiné « Urgence : … » (UrgenceBadge).
        let badge = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH[c] %@", "Urgence")
        ).firstMatch
        if badge.exists {
            print("badge d'urgence présent : \(badge.label)")
        } else {
            print("badge d'urgence non trouvé — vérifier le libellé d'accessibilité")
        }

        // Défile jusqu'aux boutons `.bordered` de la fiche (partage, rappel —
        // teinte orange —, modèles, suppression — teinte rouge) : ce sont les
        // autres teintes que `borderedTint` doit ajuster. Plusieurs passages,
        // la fiche est longue et une seule vue ne les atteint pas.
        if app.scrollViews.firstMatch.exists {
            for step in 1...4 {
                app.scrollViews.firstMatch.swipeUp()
                RunLoop.current.run(until: Date().addingTimeInterval(0.8))
                capture("fiche-document-actions-\(step)")
            }
        }

        cancel.tap()
    }

    private func capture(_ name: String) {
        let path = (shotsDir as NSString).appendingPathComponent("\(name).png")
        guard let data = XCUIScreen.main.screenshot().image.pngData() else {
            XCTFail("PNG indisponible pour \(name)")
            return
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("capture écrite : \(path)")
        } catch {
            XCTFail("écriture de \(path) impossible : \(error)")
        }
    }
}
