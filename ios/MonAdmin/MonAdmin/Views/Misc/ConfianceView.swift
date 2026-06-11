import SwiftUI

struct ConfianceView: View {
    var body: some View {
        List {
            Label("Chiffrement des données en transit (HTTPS)", systemImage: "lock.shield.fill")
            Label("Hébergement Supabase (UE possible)", systemImage: "server.rack")
            Label("Pas de revente de vos courriers", systemImage: "hand.raised.fill")
            Label("Analyse IA via serveur sécurisé", systemImage: "cpu")
        }
        .navigationTitle("Confiance")
    }
}

struct FranceConnectView: View {
    var body: some View {
        ContentUnavailableView(
            "FranceConnect",
            systemImage: "flag.fill",
            description: Text("Connexion aux services publics — intégration à venir.")
        )
        .navigationTitle("FranceConnect")
    }
}

struct ProB2BView: View {
    @State private var structure = ""
    @State private var name = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var residents = ""
    @State private var message = ""
    @State private var feedback: String?

    var body: some View {
        Form {
            Section("Votre structure") {
                TextField("Nom de la structure", text: $structure)
                TextField("Contact", text: $name)
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                TextField("Téléphone (optionnel)", text: $phone)
                    .keyboardType(.phonePad)
                TextField("Nombre de résidents (optionnel)", text: $residents)
                    .keyboardType(.numberPad)
            }
            Section("Message") {
                TextField("Votre besoin", text: $message, axis: .vertical)
                    .lineLimit(4...8)
            }
            if let feedback {
                Section { Text(feedback) }
            }
            Section {
                Button("Envoyer") {
                    Task {
                        do {
                            feedback = try await B2BService.submitContact(
                                B2BService.ContactRequest(
                                    structure: structure,
                                    name: name,
                                    email: email,
                                    phone: phone.isEmpty ? nil : phone,
                                    residents: residents.isEmpty ? nil : residents,
                                    message: message.isEmpty ? nil : message
                                )
                            )
                        } catch {
                            feedback = "Envoi impossible. Vérifiez ADMIN_API_BASE_URL."
                        }
                    }
                }
            }
        }
        .navigationTitle("Offre Pro")
    }
}

struct CommunauteView: View {
    private let articles: [(id: String, title: String, summary: String)] = [
        ("1", "Comprendre un avis d'imposition", "Les éléments essentiels à vérifier."),
        ("2", "Réagir à une facture d'énergie", "Dates, montants et droits."),
    ]

    var body: some View {
        List(articles, id: \.id) { article in
            NavigationLink(value: article.id) {
                VStack(alignment: .leading) {
                    Text(article.title).font(.headline)
                    Text(article.summary).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Communauté")
        .navigationDestination(for: String.self) { id in
            ArticleView(articleID: id)
        }
    }
}

struct ArticleView: View {
    let articleID: String

    var body: some View {
        ScrollView {
            Text("Article \(articleID) — contenu éditorial à synchroniser avec l'app Expo.")
                .padding()
        }
        .navigationTitle("Article")
    }
}
