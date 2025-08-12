import Foundation
import Combine

final class SettingsStore: ObservableObject {
    @Published var bufferSize: Int = 1024
    @Published var noiseGateDb: Float = -50 // below this dB, drop frames
    @Published var geminiApiKey: String = ""
    @Published var summaryIntervalSeconds: Int = 60
    @Published var selectedInputDeviceId: UInt32? = nil
}
