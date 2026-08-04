import SwiftUI
import Speech

struct VocalView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    @State private var transcript = ""
    @State private var response = ""
    @State private var isListening = false
    @State private var speechAuth = false
    @State private var speechRecognizer = VocalSpeechRecognizer()

    var body: some View {
        VStack(spacing: InkTheme.Spacing.lg) {
            Text(L10n.t("voice.title", language: environment.settings.language))
                .appFont(28, weight: .bold)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))

            Text(response.isEmpty ? L10n.t("voice.tap_hint", language: environment.settings.language) : response)
                .multilineTextAlignment(.center)
                .appFont(20)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .padding(InkTheme.Spacing.lg)
                .frame(maxWidth: .infinity)
                .inkCard()

            if !transcript.isEmpty {
                Text("« \(transcript) »")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task { await toggleListening() }
            } label: {
                Image(systemName: isListening ? "stop.circle.fill" : "mic.circle.fill")
                    .appFont(80)
                    .foregroundStyle(isListening ? InkTheme.Colors.danger(colorScheme) : InkTheme.Colors.accent)
            }
            .frame(minWidth: 88, minHeight: 88)
            .accessibilityLabel(isListening ? L10n.t("voice.stop", language: environment.settings.language) : L10n.t("voice.speak", language: environment.settings.language))
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("voice.title", language: environment.settings.language))
        .task { await requestSpeechAuth() }
        .onDisappear { speechRecognizer.stop() }
    }

    private func requestSpeechAuth() async {
        let status = await Self.requestSpeechStatus()
        speechAuth = status == .authorized
    }

    // MUST stay `nonisolated`. VocalView is @MainActor, so a closure written
    // inside a main-actor method inherits @MainActor isolation. SFSpeechRecognizer
    // .requestAuthorization is a legacy API that invokes its handler on a TCC
    // background queue without hopping to the main actor — entering a
    // @MainActor closure off-main trips the runtime executor assertion
    // (EXC_BREAKPOINT). Declaring this helper nonisolated makes the handler
    // closure nonisolated, so it can safely run on any thread.
    nonisolated private static func requestSpeechStatus() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { (cont: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
    }

    private func toggleListening() async {
        guard speechAuth else {
            response = L10n.t("voice.permission", language: environment.settings.language)
            return
        }
        if isListening {
            isListening = false
            speechRecognizer.stop()
            processTranscript()
            return
        }
        isListening = true
        transcript = ""
        response = L10n.t("voice.listening", language: environment.settings.language)
        do {
            try speechRecognizer.start { partial in
                transcript = partial
            }
        } catch {
            isListening = false
            response = L10n.t("voice.unavailable", language: environment.settings.language)
        }
    }

    private func processTranscript() {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            response = L10n.t("voice.nothing_heard", language: environment.settings.language)
            return
        }
        let result = AIService.shared.processVoiceCommand(
            transcription: trimmed,
            documentsCount: environment.documents.documents.count,
            language: environment.settings.language
        )
        response = result.response
        environment.history.log(.voiceQuery, title: L10n.t("history.voice_command", language: environment.settings.language), description: trimmed)
        switch result.navigation {
        case .openScanner:
            environment.router.selectedTab = .scanner
            environment.router.dismissSheet()
        case .openLastDocument:
            if let first = environment.documents.documents.first {
                environment.router.present(.result(first))
            }
        case nil:
            break
        }
    }
}
