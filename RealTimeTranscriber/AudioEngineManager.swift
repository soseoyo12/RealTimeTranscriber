import AVFoundation

/// Manages the lifecycle of `AVAudioEngine` and provides microphone audio buffers via a callback.
final class AudioEngineManager {
    private let audioEngine = AVAudioEngine()
    private var isTapInstalled = false
    var bufferSize: AVAudioFrameCount = 1024

    func start(onBuffer: @escaping (AVAudioPCMBuffer, AVAudioTime) -> Void) throws {
        // Avoid double tap installation
        if isTapInstalled == false {
            let inputNode = audioEngine.inputNode
            let inputFormat = inputNode.inputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: inputFormat) { buffer, time in
                onBuffer(buffer, time)
            }
            isTapInstalled = true
        }

        if audioEngine.isRunning == false {
            audioEngine.prepare()
            try audioEngine.start()
        }
    }

    func stop() {
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
    }

    /// Attempts to set the preferred input device if provided via CoreAudio default input.
    func refreshInputDeviceSelection() {
        // AVAudioEngine on macOS generally uses the CoreAudio default input. We can restart engine to pick up changes.
        if audioEngine.isRunning {
            audioEngine.stop()
            try? audioEngine.start()
        }
    }
}
