import XCTest
import SwiftUI
import UIKit
@testable import MonAdmin

/// Pins the WCAG AA guarantee made by `InkTheme.Colors.borderedTint(_:)` and
/// `InkTheme.Colors.readableText(onTint:fill:on:)`.
///
/// The ratios below are recomputed here from the colors the theme returns —
/// composite and luminance are written out again on purpose, so a regression in
/// the theme's search (wrong background, wrong direction, off-by-one step)
/// surfaces as a test failure instead of quietly shipping a low-contrast label.
///
/// WCAG 1.4.3 (AA) requires 4,5:1 for normal text. Every background the theme
/// actually paints behind these elements is asserted, not just the worst case
/// the helpers optimise for.
final class ContrastTests: XCTestCase {

    private static let target: CGFloat = 4.5

    // MARK: - Independent WCAG reference implementation

    private func components(_ color: Color) -> [CGFloat] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b]
    }

    private func composite(_ fg: [CGFloat], _ bg: [CGFloat], _ opacity: CGFloat) -> [CGFloat] {
        fg.enumerated().map { index, value in value * opacity + bg[index] * (1 - opacity) }
    }

    private func luminance(_ c: [CGFloat]) -> CGFloat {
        func channel(_ v: CGFloat) -> CGFloat {
            v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(c[0]) + 0.7152 * channel(c[1]) + 0.0722 * channel(c[2])
    }

    private func ratio(_ a: [CGFloat], _ b: [CGFloat]) -> CGFloat {
        let (hi, lo) = luminance(a) >= luminance(b) ? (luminance(a), luminance(b)) : (luminance(b), luminance(a))
        return (hi + 0.05) / (lo + 0.05)
    }

    private func hex(_ value: UInt32) -> [CGFloat] {
        [CGFloat((value >> 16) & 0xFF) / 255,
         CGFloat((value >> 8) & 0xFF) / 255,
         CGFloat(value & 0xFF) / 255]
    }

    private var schemes: [ColorScheme] { [.light, .dark] }

    /// Every surface the theme paints behind these elements, per scheme.
    private func backgrounds(_ scheme: ColorScheme) -> [(String, [CGFloat])] {
        scheme == .dark
            ? [("paper", hex(0x0E0E10)), ("surface", hex(0x1C1C1F)), ("tile", hex(0x26262A))]
            : [("paper", hex(0xFAFAF9)), ("surface", hex(0xFFFFFF)), ("tile", hex(0xF4F4F5))]
    }

    // MARK: - `.bordered` button: the tint paints the fill AND the label

    func testBorderedTintClearsAAOnEverySurface() {
        let tints: [(String, Color)] = [
            ("accent", InkTheme.Colors.accent),
            ("warning", Color(hex: 0xD97706)),
            ("danger", Color(hex: 0xDC2626)),
        ]
        for scheme in schemes {
            for (tintName, tint) in tints {
                let adjusted = InkTheme.Colors.borderedTint(tint, on: scheme)
                let fg = components(adjusted)
                for (bgName, bg) in backgrounds(scheme) {
                    let fill = composite(fg, bg, 0.15)
                    let measured = ratio(fg, fill)
                    XCTAssertGreaterThanOrEqual(
                        measured, Self.target,
                        "\(tintName) en mode \(scheme == .dark ? "sombre" : "clair") sur \(bgName) : \(String(format: "%.2f", measured)):1"
                    )
                }
            }
        }
    }

    /// The search must not touch a colour that already passes, otherwise the
    /// brand accent would drift in light mode. No single colour passes both
    /// schemes (it cannot be dark enough for white and light enough for
    /// near-black at once), so each mode gets its own obviously-passing input.
    func testBorderedTintLeavesPassingColorsUntouched() {
        XCTAssertEqual(InkTheme.Colors.borderedTint(Color(hex: 0x000000), on: .light),
                       Color(hex: 0x000000), "noir sur fond clair : déjà conforme, ne doit pas bouger")
        XCTAssertEqual(InkTheme.Colors.borderedTint(Color(hex: 0xFFFFFF), on: .dark),
                       Color(hex: 0xFFFFFF), "blanc sur fond sombre : déjà conforme, ne doit pas bouger")
    }

    // MARK: - Tinted badge: the fill keeps the tint, only the text moves

    func testReadableTextClearsAAOnEverySurface() {
        let tints: [(String, (ColorScheme) -> Color)] = [
            ("success", InkTheme.Colors.success),
            ("warning", InkTheme.Colors.warning),
            ("danger", InkTheme.Colors.danger),
        ]
        for scheme in schemes {
            for (tintName, tintFor) in tints {
                let tint = tintFor(scheme)
                let text = InkTheme.Colors.readableText(onTint: tint, fill: 0.13, on: scheme)
                let fg = components(text)
                let fillBase = components(tint)   // the fill keeps the ORIGINAL tint
                for (bgName, bg) in backgrounds(scheme) {
                    let fill = composite(fillBase, bg, 0.13)
                    let measured = ratio(fg, fill)
                    XCTAssertGreaterThanOrEqual(
                        measured, Self.target,
                        "badge \(tintName) en mode \(scheme == .dark ? "sombre" : "clair") sur \(bgName) : \(String(format: "%.2f", measured)):1"
                    )
                }
            }
        }
    }

    /// The badge must keep reading as red / orange / green: adjusting the text
    /// for contrast may not collapse it into neutral ink. In light mode the
    /// adjustment can only darken, so no channel may end up brighter than the
    /// original tint (that would mean the search moved the wrong way).
    func testReadableTextKeepsTheSemanticHue() {
        for tintFor in [InkTheme.Colors.success, InkTheme.Colors.warning, InkTheme.Colors.danger] {
            let tint = tintFor(.light)
            let original = components(tint)
            let adjusted = components(InkTheme.Colors.readableText(onTint: tint, fill: 0.13, on: .light))
            for index in 0..<3 {
                XCTAssertGreaterThan(adjusted[index], 0, "le canal \(index) ne doit pas être écrasé à zéro")
                XCTAssertLessThanOrEqual(adjusted[index], original[index] + 0.001,
                                         "en mode clair le texte doit être au plus aussi clair que la teinte d'origine")
            }
        }
    }
}
