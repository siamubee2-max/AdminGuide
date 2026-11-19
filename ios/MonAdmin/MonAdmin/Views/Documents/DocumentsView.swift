import SwiftUI
import AVFoundation

struct DocumentsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchText = ""
    @State private var category: DocumentCategory = .tous

    private var filtered: [AdminDocument] {
        environment.documents.documents.filter { doc in
            let cat = category == .tous || doc.categorie == category
            let search = searchText.isEmpty
                || doc.titre.localizedCaseInsensitiveContains(searchText)
                || doc.organisme.localizedCaseInsensitiveContains(searchText)
            return cat && search
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if environment.documents.isLoading && environment.documents.documents.isEmpty {
                    ProgressView(L10n.t("common.loading", language: environment.settings.language))
                } else if filtered.isEmpty {
                    ContentUnavailableView(
                        L10n.t("docs.title", language: environment.settings.language),
                        systemImage: "folder",
                        description: Text(L10n.t("docs.empty", language: environment.settings.language))
                    )
                } else {
                    listContent
                }
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .navigationTitle(L10n.t("docs.title", language: environment.settings.language))
            .searchable(text: $searchText, prompt: L10n.t("search.placeholder", language: environment.settings.language))
            .refreshable { await environment.documents.load(language: environment.settings.language) }
        }
    }

    private var listContent: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(DocumentCategory.allCases, id: \.self) { cat in
                            Button { category = cat } label: {
                                Text(cat.localizedLabel(environment.settings.language))
                                    .appFont(15, weight: .medium)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(
                                        category == cat ? InkTheme.Colors.foreground(colorScheme) : InkTheme.Colors.tile(colorScheme),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(
                                        category == cat ? InkTheme.Colors.paper(colorScheme) : InkTheme.Colors.secondary(colorScheme)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
            ForEach(filtered) { doc in
                Button {
                    environment.router.present(.result(doc))
                } label: {
                    DocumentRow(document: doc)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .onDelete { offsets in
                for i in offsets {
                    environment.documents.remove(id: filtered[i].id)
                }
            }
        }
        .listStyle(.plain)
    }
}

struct DocumentDetailView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let document: AdminDocument

    @State private var isSpeaking = false
    @State private var showTemplates = false
    @State private var showFamilyShare = false
    @State private var showDeleteAlert = false
    @State private var showReminderMenu = false
    @State private var reminderFeedback: String?
    @State private var synthesizer = SpeechSynthesizer()

    private var shareText: String {
        var parts = [document.organisme, document.titre, document.explication, "Action : \(document.action)"]
        if let m = document.montant { parts.insert("Montant : \(m)", at: 2) }
        if let d = document.dateLimite { parts.insert("Échéance : \(d)", at: 2) }
        return parts.joined(separator: "\n\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InkTheme.Spacing.lg) {
                header
                if let level = document.scamRisk {
                    RiskBanner(level: level, signals: document.riskSignals ?? [])
                }
                if document.montant != nil || document.dateLimite != nil { metaRow }
                infoCard(L10n.t("doc.explanation", language: environment.settings.language), document.explication, "text.book.closed.fill")
                infoCard(L10n.t("doc.recommended_action", language: environment.settings.language), document.action, "checkmark.circle.fill")
                if let actions = document.actions, !actions.isEmpty {
                    ActionsCard(actions: actions)
                }
                if let summary = document.familySummary, !summary.isEmpty {
                    FamilySummaryCard(summary: summary)
                }
                if let path = document.imagePath, let img = UIImage(contentsOfFile: path) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))
                }
                actionBar
                divider
                secondaryActions
            }
            .padding(InkTheme.Spacing.lg)
        }
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(document.organisme)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showTemplates) {
            ResponseTemplatesView(document: document)
                .environment(environment)
        }
        .sheet(isPresented: $showFamilyShare) {
            ShareDocumentView(document: document)
                .environment(environment)
        }
        .alert(L10n.t("doc.delete_title", language: environment.settings.language), isPresented: $showDeleteAlert) {
            Button(L10n.t("common.delete", language: environment.settings.language), role: .destructive) {
                environment.documents.remove(id: document.id)
                dismiss()
            }
            Button(L10n.t("common.cancel", language: environment.settings.language), role: .cancel) {}
        } message: {
            Text(L10n.t("doc.delete_irreversible", language: environment.settings.language))
        }
        .onAppear {
            environment.history.log(.view, title: L10n.t("history.doc_viewed", language: environment.settings.language), description: document.titre, document: document)
        }
        .onDisappear { synthesizer.stop() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: InkTheme.Spacing.sm) {
            HStack {
                UrgenceBadge(level: document.urgence)
                Spacer()
                Text(document.dateAjout)
                    .font(.caption)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
            }
            Text(document.titre)
                .appFont(27, weight: .bold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            Label(document.organisme, systemImage: "building.2")
                .appFont(16)
                .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
        }
    }

    @ViewBuilder
    private var metaRow: some View {
        HStack(spacing: InkTheme.Spacing.md) {
            if let montant = document.montant {
                metaChip(montant, "eurosign.circle.fill", Color(hex: 0xD97706))
            }
            if let date = document.dateLimite {
                metaChip(date, "calendar.badge.exclamationmark", Color(hex: 0xDC2626))
            }
        }
    }

    private func metaChip(_ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(value).appFont(15, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
    }

    private func infoCard(_ title: String, _ content: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .appFont(17, weight: .semibold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
            Text(content)
                .appFont(18)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }

    private var actionBar: some View {
        HStack(spacing: InkTheme.Spacing.sm) {
            tinyButton(symbol: isSpeaking ? "stop.circle.fill" : "speaker.wave.2.fill",
                       label: isSpeaking ? L10n.t("voice.stop", language: environment.settings.language) : L10n.t("result.read", language: environment.settings.language),
                       tint: isSpeaking ? Color(hex: 0xDC2626) : InkTheme.Colors.accent) {
                if isSpeaking { synthesizer.stop(); isSpeaking = false }
                else { synthesizer.speak(shareText); isSpeaking = true }
            }
            tinyButton(symbol: "doc.on.doc.fill", label: L10n.t("common.copy", language: environment.settings.language), tint: InkTheme.Colors.accent) {
                UIPasteboard.general.string = shareText
            }
            ShareLink(item: shareText) {
                VStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up.fill").font(.title2)
                    Text(L10n.t("common.share", language: environment.settings.language)).font(.caption)
                }
                .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
            if document.dateLimite != nil {
                tinyButton(symbol: "bell.fill", label: L10n.t("result.reminder", language: environment.settings.language), tint: Color(hex: 0xD97706)) {
                    showReminderMenu = true
                }
                .confirmationDialog(L10n.t("doc.reminder_schedule_title", language: environment.settings.language), isPresented: $showReminderMenu) {
                    Button(L10n.t("doc.reminder_day_before", language: environment.settings.language)) { Task { await scheduleReminder(days: 1) } }
                    Button(L10n.t("doc.reminder_3days", language: environment.settings.language)) { Task { await scheduleReminder(days: 3) } }
                    Button(L10n.t("doc.reminder_1week", language: environment.settings.language)) { Task { await scheduleReminder(days: 7) } }
                    Button(L10n.t("common.cancel", language: environment.settings.language), role: .cancel) {}
                } message: {
                    Text(L10n.t("doc.reminder_set", language: environment.settings.language))
                }
            }
        }
    }

    private func tinyButton(symbol: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title2)
                Text(label).font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(.bordered)
        // `.bordered` paints the fill with ~15 % of the tint and draws the label
        // in it: the raw tint only reaches 4,2:1 (light) / 2,9:1 (dark).
        .tint(InkTheme.Colors.borderedTint(tint, on: colorScheme))
    }

    private var divider: some View { Divider().padding(.vertical, 4) }

    private var secondaryActions: some View {
        VStack(spacing: InkTheme.Spacing.sm) {
            Button { showTemplates = true } label: {
                Label(L10n.t("result.templates", language: environment.settings.language), systemImage: "pencil.and.list.clipboard")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))

            if environment.premium.tier.isFamily {
                Button { showFamilyShare = true } label: {
                    Label(L10n.t("result.share_family", language: environment.settings.language), systemImage: "person.2.fill")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
            }

            Button(role: .destructive) { showDeleteAlert = true } label: {
                Label(L10n.t("common.delete", language: environment.settings.language), systemImage: "trash")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(Color(hex: 0xDC2626), on: colorScheme))
        }
    }

    private func scheduleReminder(days: Int) async {
        await NotificationService.shared.requestPermission()
        do {
            try await NotificationService.shared.scheduleReminder(for: document, daysBeforeDeadline: days)
            environment.history.log(
                .reminderSet,
                title: L10n.t("history.reminder_set", language: environment.settings.language),
                description: L10n.plural("history.reminder_desc", count: days, language: environment.settings.language, document.titre),
                document: document
            )
        } catch {
            // Silently handle — notification permission might be denied
        }
    }
}

// Simple wrapper to avoid Sendable issues with AVSpeechSynthesizer in @State
@MainActor
private final class SpeechSynthesizer {
    private let av = AVSpeechSynthesizer()

    func speak(_ text: String, language: String = "fr-FR") {
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: language)
        u.rate = 0.48
        av.speak(u)
    }

    func stop() {
        av.stopSpeaking(at: .immediate)
    }
}

private struct DocumentRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let document: AdminDocument

    var body: some View {
        HStack(spacing: InkTheme.Spacing.md) {
            Image(systemName: document.categorie.symbolName)
                .appFont(20)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .frame(width: 46, height: 46)
                .background(InkTheme.Colors.tile(colorScheme), in: RoundedRectangle(cornerRadius: InkTheme.Radius.tile, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(document.titre)
                    .appFont(17, weight: .medium)
                    .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                    .lineLimit(2)
                Text(document.organisme)
                    .appFont(14)
                    .foregroundStyle(InkTheme.Colors.secondary(colorScheme))
            }
            Spacer()
            UrgenceBadge(level: document.urgence)
        }
        .padding(InkTheme.Spacing.md)
        .inkCard()
    }
}
