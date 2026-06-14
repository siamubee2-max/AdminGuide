import AVFoundation
import Speech

@MainActor
final class VocalSpeechRecognizer {
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let recognizer: SFSpeechRecognizer?
    private var tapInstalled = false

    init(locale: Locale = Locale(identifier: "fr_FR")) {
        recognizer = SFSpeechRecognizer(locale: locale)
    }

    var isRunning: Bool { audioEngine.isRunning }

    func start(onUpdate: @escaping (String) -> Void) throws {
        guard let recognizer, recognizer.isAvailable else {
            throw VocalSpeechError.unavailable
        }
        stop()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { throw VocalSpeechError.unavailable }
        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    onUpdate(result.bestTranscription.formattedString)
                }
                if error != nil || result?.isFinal == true {
                    self.stop()
                }
            }
        }

        let format = inputNode.outputFormat(forBus: 0)
        // installTap raises an unrecoverable exception if the input format is
        // invalid (sample rate / channel count of 0), which happens when the
        // mic isn't available yet. Bail out cleanly instead of crashing.
        guard format.sampleRate > 0, format.channelCount > 0 else {
            stop()
            throw VocalSpeechError.unavailable
        }
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            recognitionRequest.append(buffer)
        }
        tapInstalled = true
        audioEngine.prepare()
        try audioEngine.start()
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    enum VocalSpeechError: Error {
        case unavailable
    }
}
