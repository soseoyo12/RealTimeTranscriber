import Foundation
import SwiftUI
import Accelerate
import AVFoundation

@MainActor
final class TranscriptionViewModel: ObservableObject {
    @Published var liveText: String = ""
    @Published var isRecording: Bool = false
    @Published var inputLevel: CGFloat = 0.0
    @Published var summaryText: String = ""
    @Published var correctedText: String = ""

    // Locale handling
    let availableLocales: [(id: String, name: String)] = [
        ("ko-KR", "한국어"),
        ("en-US", "English (US)"),
        ("ja-JP", "日本語")
    ]
    @Published var selectedLocaleId: String = "ko-KR"
    var selectedLocale: Locale { Locale(identifier: selectedLocaleId) }

    private let audioManager = AudioEngineManager()
    private var speechService = SpeechService(locale: Locale(identifier: "ko-KR"))
    let settings = SettingsStore()
    private var summarizationTask: Task<Void, Never>? = nil
    private var correctionTask: Task<Void, Never>? = nil

    func start() {
        guard isRecording == false else { return }
        liveText = ""

        Task {
            do {
                // Request permissions
                try await Permissions.requestMicrophone()
                try await Permissions.requestSpeech()

                // Recreate speech service with current locale
                self.speechService = SpeechService(locale: self.selectedLocale)

                try speechService.startRecognition { [weak self] partial, isFinal in
                    guard let self else { return }
                    if isFinal {
                        if self.liveText.isEmpty {
                            self.liveText = partial
                        } else {
                            self.liveText += "\n" + partial
                        }
                    } else {
                        self.liveText = partial
                    }
                }

                audioManager.bufferSize = AVAudioFrameCount(max(128, min(8192, settings.bufferSize)))
                audioManager.refreshInputDeviceSelection()
                try audioManager.start { [weak self] buffer, time in
                    guard let self else { return }
                    // Update input level and apply simple noise gate
                    let level = self.calculateLevel(from: buffer)
                    DispatchQueue.main.async {
                        self.inputLevel = CGFloat(level)
                    }
                    if level > 0.0 {
                        self.speechService.appendAudioBuffer(buffer, at: time)
                    }
                }
                isRecording = true

                // Start live correction (continuous)
                startLiveCorrection()
            } catch {
                self.liveText = "시작 오류: \(error.localizedDescription)"
                self.isRecording = false
            }
        }
    }

    func stop() {
        audioManager.stop()
        speechService.stop()
        isRecording = false
        summarizationTask?.cancel()
        summarizationTask = nil
        correctionTask?.cancel()
        correctionTask = nil
    }

    private func calculateLevel(from buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)
        if frameLength == 0 { return 0 }

        var rms: Float = 0
        vDSP_rmsqv(channelData, 1, &rms, vDSP_Length(frameLength))
        let avgPower = 20 * log10f(rms)
        // Drop frames under noise gate
        if avgPower < settings.noiseGateDb { return 0 }
        let minDb: Float = -80
        let normalized = max(0, min(1, (avgPower - minDb) / -minDb))
        return normalized
    }

    private func startLiveCorrection() {
        correctionTask?.cancel()
        let apiKey = settings.geminiApiKey
        guard apiKey.isEmpty == false else { return }
        let corrector = GeminiCorrector(apiKey: apiKey)

        // Debounced correction loop while recording
        correctionTask = Task { [weak self] in
            guard let self else { return }
            var lastSent = ""
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000) // 5s debounce
                if Task.isCancelled { break }
                let current = self.liveText
                guard current.isEmpty == false else { continue }
                // Only send when content meaningfully changes
                if current == lastSent { continue }
                lastSent = current
                do {
                    let lang = self.selectedLocaleId.hasPrefix("ko") ? "ko" : (self.selectedLocaleId.hasPrefix("en") ? "en" : "ko")
                    let corrected = try await corrector.correct(text: current, language: lang)
                    await MainActor.run {
                        self.correctedText = corrected
                    }
                } catch {
                    await MainActor.run {
                        self.correctedText = "교정 오류: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    private func startPeriodicSummarization() {
        summarizationTask?.cancel()
        let interval = max(15, settings.summaryIntervalSeconds)
        let apiKey = settings.geminiApiKey
        guard apiKey.isEmpty == false else { return }
        let summarizer = GeminiSummarizer(apiKey: apiKey)

        summarizationTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
                if Task.isCancelled { break }
                await self.summarizeNowInternal(using: summarizer)
            }
        }
    }

    func summarizeNow() {
        let apiKey = settings.geminiApiKey
        guard apiKey.isEmpty == false else {
            self.summaryText = "요약 오류: Gemini API Key가 설정되지 않았습니다."
            return
        }
        let summarizer = GeminiSummarizer(apiKey: apiKey)
        Task { [weak self] in
            guard let self else { return }
            await self.summarizeNowInternal(using: summarizer)
        }
    }

    private func summarizeNowInternal(using summarizer: GeminiSummarizer) async {
        let text = self.liveText
        guard text.isEmpty == false else { return }
        do {
            let lang = self.selectedLocaleId.hasPrefix("ko") ? "ko" : (self.selectedLocaleId.hasPrefix("en") ? "en" : "ko")
            let summary = try await summarizer.summarize(text: text, language: lang)
            await MainActor.run {
                self.summaryText = summary
            }
        } catch {
            await MainActor.run {
                self.summaryText = "요약 오류: \(error.localizedDescription)"
            }
        }
    }
}
