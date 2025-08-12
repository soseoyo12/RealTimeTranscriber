//
//  ContentView.swift
//  RealTimeTranscriber
//
//  Created by SeongYongSong on 8/12/25.
//

import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var viewModel = TranscriptionViewModel()
    @State private var settingsWindow: NSWindow?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            transcriptArea
            Divider()
            controls
        }
        .frame(minWidth: 720, minHeight: 520)
        .background(.thinMaterial)
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "waveform")
                    .foregroundStyle(.tint)
                Text("RealTimeTranscriber")
                    .font(.title3).bold()
            }
            Spacer()
            Picker("언어", selection: $viewModel.selectedLocaleId) {
                ForEach(viewModel.availableLocales, id: \.id) { locale in
                    Text(locale.name).tag(locale.id)
                }
            }
            .pickerStyle(.menu)
            recordingBadge
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var recordingBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(viewModel.isRecording ? Color.red : Color.gray)
                .frame(width: 10, height: 10)
                .shadow(color: viewModel.isRecording ? .red.opacity(0.6) : .clear, radius: 4)
                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: viewModel.isRecording)
            Text(viewModel.isRecording ? "Recording" : "Idle")
                .foregroundStyle(.secondary)
        }
    }

    private var transcriptArea: some View {
        VStack(alignment: .leading, spacing: 12) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(viewModel.liveText.isEmpty ? "마이크를 시작하면 여기에 전사 결과가 표시됩니다." : viewModel.liveText)
                                    .font(.system(.body, design: .rounded))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(16)
                                    .textSelection(.enabled)
                                Color.clear.frame(height: 1).id("bottom")
                            }
                        }
                        .onChange(of: viewModel.liveText) { _, _ in
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo("bottom", anchor: .bottom)
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                )
                .shadow(color: .black.opacity(0.06), radius: 8, y: 2)

            // Level meter
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gray.opacity(0.15))
                    Capsule().fill(LinearGradient(colors: [.green, .yellow, .orange, .red], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * viewModel.inputLevel))
                        .animation(.easeOut(duration: 0.1), value: viewModel.inputLevel)
                }
            }
            .frame(height: 8)

            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "checkmark.seal")
                                .foregroundStyle(.tint)
                            Text("교정된 전사")
                                .font(.headline)
                            Spacer()
                        }
                        Text(viewModel.correctedText.isEmpty ? "실시간 교정 결과가 여기에 표시됩니다. Settings에서 Gemini API Key를 입력하세요." : viewModel.correctedText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(12)
                )
                .shadow(color: .black.opacity(0.04), radius: 6, y: 1)
        }
        .padding(16)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.isRecording ? viewModel.stop() : viewModel.start()
            } label: {
                Label(viewModel.isRecording ? "Stop" : "Start", systemImage: viewModel.isRecording ? "stop.circle.fill" : "record.circle.fill")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.space, modifiers: [])

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(viewModel.liveText, forType: .string)
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.liveText.isEmpty)

            Button(role: .destructive) {
                viewModel.liveText = ""
            } label: {
                Label("Clear", systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.liveText.isEmpty)

            Spacer()

            Button {
                openSettingsWindow()
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
    }

    private func openSettingsWindow() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let controller = NSHostingController(rootView: SettingsView(store: viewModel.settings))
        let window = NSWindow(contentViewController: controller)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 640, height: 560))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window

        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
            self.settingsWindow = nil
        }
    }
}

#Preview {
    ContentView()
}
