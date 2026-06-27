import SwiftUI

struct ShareDocumentView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let document: AdminDocument

    @State private var selectedIDs: Set<String> = []
    @State private var message = ""
    @State private var isSharing = false
    @State private var shareComplete = false

    var body: some View {
        NavigationStack {
            Group {
                if environment.family.members.isEmpty {
                    emptyState
                } else {
                    formContent
                }
            }
            .navigationTitle("Partager avec la famille")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .task { await environment.family.load() }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Aucun membre",
            systemImage: "person.2",
            description: Text("Ajoutez des membres depuis l'écran Famille pour pouvoir partager des documents.")
        )
        .overlay(alignment: .bottom) {
            Button("Gérer la famille") {
                dismiss()
                environment.router.present(.family)
            }
            .buttonStyle(.borderedProminent)
            .padding()
        }
    }

    private var formContent: some View {
        List {
            Section("Membres") {
                ForEach(environment.family.members) { member in
                    memberRow(member)
                }
            }

            Section("Message (optionnel)") {
                TextField("Ex : Voici le document important…", text: $message, axis: .vertical)
                    .lineLimit(3...5)
                    .appFont(17)
            }

            if let existing = environment.family.getShares(for: document.id) {
                Section("Déjà partagé avec") {
                    let names = existing.sharedWith
                        .compactMap { id in environment.family.members.first { $0.id == id }?.prenom }
                        .joined(separator: ", ")
                    Label(names.isEmpty ? "inconnu" : names, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(InkTheme.Colors.accent)
                }
            }

            Section {
                if shareComplete {
                    Label("Document partagé avec succès", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(InkTheme.Colors.accent)
                } else {
                    Button {
                        Task { await doShare() }
                    } label: {
                        if isSharing {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Label("Partager (\(selectedIDs.count) membre\(selectedIDs.count > 1 ? "s" : ""))",
                                  systemImage: "square.and.arrow.up.fill")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(selectedIDs.isEmpty || isSharing)
                }
            }
        }
    }

    private func memberRow(_ member: FamilyMember) -> some View {
        Button {
            if selectedIDs.contains(member.id) {
                selectedIDs.remove(member.id)
            } else {
                selectedIDs.insert(member.id)
            }
        } label: {
            HStack {
                Image(systemName: member.avatarSymbol)
                    .foregroundStyle(InkTheme.Colors.accent)
                    .frame(width: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(member.prenom).font(.headline)
                    Text(member.role.localizedLabel(environment.settings.language))
                        .font(.caption)
                        .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
                }
                Spacer()
                Image(systemName: selectedIDs.contains(member.id) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedIDs.contains(member.id) ? InkTheme.Colors.accent : .secondary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        // Expose selection state to VoiceOver / Switch Control instead of
        // relying on the checkmark icon + color alone.
        .accessibilityLabel("\(member.prenom), \(member.role.localizedLabel(environment.settings.language))")
        .accessibilityValue(selectedIDs.contains(member.id) ? "Sélectionné" : "Non sélectionné")
        .accessibilityAddTraits(
            selectedIDs.contains(member.id) ? [.isButton, .isSelected] : .isButton
        )
        .accessibilityHint("Touchez pour partager avec cette personne")
    }

    private func doShare() async {
        isSharing = true
        defer { isSharing = false }
        environment.family.shareDocument(
            document.id,
            documentTitle: document.titre,
            with: Array(selectedIDs),
            message: message.isEmpty ? nil : message
        )
        environment.history.log(
            .share,
            title: "Document partagé",
            description: document.titre,
            document: document
        )
        shareComplete = true
        try? await Task.sleep(for: .seconds(1.5))
        dismiss()
    }
}
