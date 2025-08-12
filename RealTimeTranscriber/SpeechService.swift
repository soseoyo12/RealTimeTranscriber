import Foundation
import AVFoundation
import Speech

/// Wraps Apple's Speech framework for streaming speech recognition.
final class SpeechService {
    private let speechRecognizer: SFSpeechRecognizer
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    init(locale: Locale = Locale(identifier: "ko-KR")) {
        // Fallback to default if given locale is unsupported
        self.speechRecognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer()!
    }

    func requestAuthorization() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            SFSpeechRecognizer.requestAuthorization { status in
                switch status {
                case .authorized:
                    continuation.resume()
                case .denied:
                    continuation.resume(throwing: NSError(domain: "SpeechService", code: 1, userInfo: [NSLocalizedDescriptionKey: "음성 인식 권한이 거부되었습니다."]))
                case .restricted:
                    continuation.resume(throwing: NSError(domain: "SpeechService", code: 2, userInfo: [NSLocalizedDescriptionKey: "이 기기에서 음성 인식이 제한되어 있습니다."]))
                case .notDetermined:
                    continuation.resume(throwing: NSError(domain: "SpeechService", code: 3, userInfo: [NSLocalizedDescriptionKey: "음성 인식 권한 상태가 결정되지 않았습니다."]))
                @unknown default:
                    continuation.resume(throwing: NSError(domain: "SpeechService", code: -1, userInfo: [NSLocalizedDescriptionKey: "알 수 없는 권한 상태입니다."]))
                }
            }
        }
    }

    func startRecognition(onResult: @escaping (_ text: String, _ isFinal: Bool) -> Void) throws {
        stop()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.recognitionRequest = request

        self.recognitionTask = speechRecognizer.recognitionTask(with: request) { result, error in
            if let result = result {
                onResult(result.bestTranscription.formattedString, result.isFinal)
            }
            if let error = error {
                onResult("오류: \(error.localizedDescription)", true)
            }
        }
    }

    func appendAudioBuffer(_ buffer: AVAudioPCMBuffer, at: AVAudioTime) {
        recognitionRequest?.append(buffer)
    }

    func stop() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
    }
}
