import SwiftUI
import PDFKit
import Speech
import AVFoundation

class PDFVoiceReaderVM: NSObject, ObservableObject, SFSpeechRecognizerDelegate {
    @Published var pdfDocument: PDFDocument?
    @Published var pageIndex: Int = 0
    @Published var isListening: Bool = false
    @Published var lastCommand: String = ""

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-TW"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    override init() {
        super.init()
        speechRecognizer?.delegate = self
        requestSpeechAuthorization()
    }

    // MARK: - PDF Management

    func loadPDF(from url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: tempURL)
        try? FileManager.default.copyItem(at: url, to: tempURL)

        guard let doc = PDFDocument(url: tempURL) else { return }
        pdfDocument = doc
        pageIndex = 0
        startListening()
    }

    var pageCount: Int { pdfDocument?.pageCount ?? 0 }

    func nextPage() {
        guard let pdf = pdfDocument, pageIndex < pdf.pageCount - 1 else { return }
        pageIndex += 1
        lastCommand = "下一頁"
    }

    func previousPage() {
        guard pageIndex > 0 else { return }
        pageIndex -= 1
        lastCommand = "上一頁"
    }

    // MARK: - Voice Recognition

    func startListening() {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else { return }

        stopListening()

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("Audio session setup failed: \(error)")
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let inputNode = audioEngine.inputNode

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }

            if let result = result {
                let command = result.bestTranscription.formattedString
                DispatchQueue.main.async { self.processVoiceCommand(command) }
            }

            if error != nil || (result?.isFinal ?? false) {
                self.audioEngine.stop()
                inputNode.removeTap(onBus: 0)
                self.recognitionRequest = nil
                self.recognitionTask = nil
                DispatchQueue.main.async {
                    self.isListening = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self.startListening()
                    }
                }
            }
        }

        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }

        audioEngine.prepare()

        do {
            try audioEngine.start()
            DispatchQueue.main.async { self.isListening = true }
        } catch {
            print("Audio engine failed to start: \(error)")
        }
    }

    func stopListening() {
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isListening = false
    }

    func processVoiceCommand(_ command: String) {
        if command.contains("下一頁") || command.contains("翻頁") {
            nextPage()
        } else if command.contains("上一頁") || command.contains("返回") {
            previousPage()
        }
    }

    private func requestSpeechAuthorization() {
        SFSpeechRecognizer.requestAuthorization { status in
            if status != .authorized {
                print("Speech recognition not authorized: \(status.rawValue)")
            }
        }
    }

    // MARK: - SFSpeechRecognizerDelegate

    func speechRecognizer(_ speechRecognizer: SFSpeechRecognizer, availabilityDidChange available: Bool) {
        if available {
            startListening()
        } else {
            stopListening()
        }
    }
}
