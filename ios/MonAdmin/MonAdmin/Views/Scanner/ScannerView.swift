import SwiftUI
import PhotosUI

struct ScannerView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    @State private var pickerItem: PhotosPickerItem?
    @State private var capturedImage: UIImage?
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var showCamera = false
    @State private var savedImagePath: String?

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: InkTheme.Spacing.lg) {
                    instructionCard
                    if let capturedImage {
                        Image(uiImage: capturedImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: InkTheme.Radius.card, style: .continuous))
                    }
                    if isAnalyzing {
                        ProgressView(L10n.t("common.loading", language: lang))
                    }
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(InkTheme.Colors.danger(colorScheme))
                            .multilineTextAlignment(.center)
                    }
                    captureActions
                }
                .padding(InkTheme.Spacing.lg)
            }
            .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
            .navigationTitle(L10n.t("scanner.title", language: lang))
            .fullScreenCover(isPresented: $showCamera) {
                DocumentCameraView { image in
                    capturedImage = image
                    savedImagePath = saveImage(image)
                    Task { await runAnalysis() }
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        capturedImage = image
                        savedImagePath = saveImage(image)
                        await runAnalysis()
                    }
                }
            }
        }
    }

    private var instructionCard: some View {
        HStack(alignment: .top, spacing: InkTheme.Spacing.md) {
            Image(systemName: "lightbulb.fill")
                .appFont(18)
                .foregroundStyle(InkTheme.Colors.accent)
            Text(L10n.t("scanner.hint", language: lang))
                .appFont(16)
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(InkTheme.Spacing.lg)
        .inkCard()
    }

    private var captureActions: some View {
        VStack(spacing: InkTheme.Spacing.md) {
            InkPrimaryButton(
                title: L10n.t("scanner.camera", language: lang),
                leadingSystemImage: "camera.fill",
                trailingSystemImage: nil
            ) {
                guard environment.usage.canScan(tier: environment.premium.tier) else {
                    environment.router.present(.premium)
                    return
                }
                showCamera = true
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label(L10n.t("scanner.gallery", language: lang), systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .buttonStyle(.bordered)
            .tint(InkTheme.Colors.borderedTint(InkTheme.Colors.accent, on: colorScheme))
        }
    }

    private func runAnalysis() async {
        guard let capturedImage else { return }
        // Authoritative, server-side check-and-consume of one free scan. Premium
        // bypasses inside consume(tier:); a reached limit routes to the paywall.
        guard await environment.usage.consume(tier: environment.premium.tier) else {
            environment.router.present(.premium)
            return
        }
        isAnalyzing = true
        errorMessage = nil
        defer { isAnalyzing = false }
        do {
            let result = try await AIService.shared.analyze(image: capturedImage, language: lang)
            environment.router.present(.analysis(result, imagePath: savedImagePath))
        } catch {
            errorMessage = L10n.t("scanner.error", language: lang)
        }
    }

    private func saveImage(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("scan-\(UUID().uuidString).jpg")
        try? data.write(to: url)
        return url.path
    }
}
