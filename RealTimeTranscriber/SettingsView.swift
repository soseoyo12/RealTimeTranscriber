import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        ScrollView {
            Form {
            Section("Microphone") {
                // Input device picker
                DevicePicker(selectedId: $store.selectedInputDeviceId)

                HStack {
                    Text("Buffer Size")
                    Spacer()
                    Stepper(value: $store.bufferSize, in: 128...8192, step: 128) {
                        Text("\(store.bufferSize)")
                            .monospacedDigit()
                    }
                    .frame(width: 200)
                }
                HStack {
                    Text("Noise Gate (dB)")
                    Spacer()
                    Slider(value: Binding(get: { Double(store.noiseGateDb) }, set: { store.noiseGateDb = Float($0) }), in: -80 ... -10)
                        .frame(width: 200)
                    Text(String(format: "%.0f dB", store.noiseGateDb))
                        .monospacedDigit()
                }
            }

            Section("Summarization") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Gemini API Key")
                        Spacer()
                        SecureField("AIza...", text: $store.geminiApiKey)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 260)
                    }
                    Text("Google Generative Language API 키를 입력하세요. 요약 기능에 필요합니다.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Interval (sec)")
                    Spacer()
                    Stepper(value: $store.summaryIntervalSeconds, in: 15...600, step: 15) {
                        Text("\(store.summaryIntervalSeconds)s")
                            .monospacedDigit()
                    }
                }
            }
            }
            .formStyle(.grouped)
            .padding(20)
        }
        .frame(minWidth: 560, minHeight: 520)
    }
}

private struct DevicePicker: View {
    @Binding var selectedId: UInt32?
    @State private var devices: [AudioDevice] = []

    var body: some View {
        HStack {
            Text("Input Device")
            Spacer()
            Picker("Input Device", selection: Binding(get: {
                selectedId ?? AudioDeviceManager.getDefaultInputDeviceID() ?? 0
            }, set: { new in
                selectedId = new == 0 ? nil : new
            })) {
                let list = devices
                ForEach(list) { dev in
                    Text(dev.name).tag(dev.id)
                }
            }
            .frame(width: 260)
            .onAppear {
                devices = AudioDeviceManager.listInputDevices()
            }
            Button {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.sound?Input") {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Image(systemName: "gear")
            }
            .help("시스템 사운드 입력 장치 설정 열기")
        }
    }
}
