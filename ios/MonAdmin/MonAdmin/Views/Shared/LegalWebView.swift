import SwiftUI
import WebKit

enum LegalPage: String {
    case privacy = "privacy-policy"
    case terms = "terms-of-use"
    case faq = "faq"

    var title: String {
        switch self {
        case .privacy: "Confidentialité"
        case .terms: "CGU"
        case .faq: "FAQ"
        }
    }

    var bundledHTMLName: String? {
        switch self {
        case .privacy: "privacy-policy"
        case .terms: "terms-of-use"
        case .faq: nil
        }
    }
}

struct LegalWebView: View {
    let page: LegalPage

    var body: some View {
        Group {
            if page == .faq {
                FAQView()
            } else if let name = page.bundledHTMLName,
                      let url = Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "Legal") {
                WebView(url: url)
            } else {
                ContentUnavailableView("Contenu indisponible", systemImage: "doc.text")
            }
        }
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView()
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

private struct FAQView: View {
    @State private var expanded: String?

    private let items: [(String, String)] = [
        ("Comment scanner un courrier ?", "Ouvrez l'onglet Scanner, prenez une photo ou importez une image. L'IA analyse le document et vous explique quoi faire."),
        ("Mes données sont-elles sécurisées ?", "Vos documents sont stockés sur votre appareil et synchronisés avec votre compte Supabase si configuré. Consultez la politique de confidentialité."),
        ("Comment partager avec ma famille ?", "L'offre Famille permet d'inviter des proches depuis l'écran Famille."),
    ]

    var body: some View {
        List {
            ForEach(items, id: \.0) { item in
                DisclosureGroup(isExpanded: Binding(
                    get: { expanded == item.0 },
                    set: { expanded = $0 ? item.0 : nil }
                )) {
                    Text(item.1)
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                } label: {
                    Text(item.0)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                }
            }
        }
    }
}
