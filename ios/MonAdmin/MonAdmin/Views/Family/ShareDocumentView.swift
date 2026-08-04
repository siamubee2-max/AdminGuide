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
            .navigationTitle(L10n.t("family.share_title", language: environment.settings.language))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("common.cancel", language: environment.settings.language)) { dismiss() }
                }
            }
            .task { await environment.family.load() }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            L10n.t("family.no_members", language: environment.settings.language),
            systemImage: "person.2",
            description: Text(L10n.t("family.add_first", language: environment.settings.language))
        )
        .overlay(alignment: .bottom) {
            Button(L10n.t("family.manage", language: environment.settings.language)) {
                dismiss()
                environment.router.present(.family)
            }
            .buttonStyle(.borderedProminent)
            .padding()
        }
    }

    private var formContent: some View {
        List {
            Section(L10n.t("family.members_section", language: environment.settings.language)) {
                ForEach(environment.family.members) { member in
                    memberRow(member)
                }
            }

            Section(L10n.t("family.message_section", language: environment.settings.language)) {
                TextField(L10n.t("family.message_placeholder", language: environment.settings.language), text: $message, axis: .vertical)
                    .lineLimit(3...5)
                    .appFont(17)
            }

            if let existing = environment.family.getShares(for: document.id) {
                Section(L10n.t("family.already_shared", language: environment.settings.language)) {
                    let names = existing.sharedWith
                        .compactMap { id in environment.family.members.first { $0.id == id }?.prenom }
                        .joined(separator: ", ")
                    Label(names.isEmpty ? L10n.t("family.unknown", language: environment.settings.language) : names, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(InkTheme.Colors.accent)
                }
            }

            Section {
                if shareComplete {
                    Label(L10n.t("family.share_success", language: environment.settings.language), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(InkTheme.Colors.accent)
                } else {
                    Button {
                        Task { await doShare() }
                    } label: {
                        if isSharing {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Label(L10n.plural("family.share_button", count: selectedIDs.count, language: environment.settings.language),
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
        .accessibilityValue(selectedIDs.contains(member.id) ? L10n.t("common.selected", language: environment.settings.language) : L10n.t("common.not_selected", language: environment.settings.language))
        .accessibilityAddTraits(
            selectedIDs.contains(member.id) ? [.isButton, .isSelected] : .isButton
        )
        .accessibilityHint(L10n.t("family.share_hint", language: environment.settings.language))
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
            title: L10n.t("history.doc_shared", language: environment.settings.language),
            description: document.titre,
            document: document
        )
        shareComplete = true
        try? await Task.sleep(for: .seconds(1.5))
        dismiss()
    }
}
