import SwiftUI

final class AppState: ObservableObject {
    @Published var isRecording = false
    @Published var status: String = "Listo"

    // Ajustes (puedes persistir en UserDefaults)
    @AppStorage("whisperBinaryPath") var whisperBinaryPath: String = "\(NSHomeDirectory())/bin/whisper-cli"
    @AppStorage("whisperModelPath") var whisperModelPath: String = "\(NSHomeDirectory())/Modelos/ggml-small.bin"
    @AppStorage("languageCode") var languageCode: String = "es" // "auto" para autodetección
}

struct ContentView: View {
    @StateObject private var state = AppState()
    private let hotkey = HotkeyGlobal()
    private let recorder = Recorder()
    private let transcriber = Transcriber()
    private let paster = Paster()

    var body: some View {
        VStack(spacing: 14) {
            Text("Push‑to‑Talk (toggle)").font(.title2).bold()
            HStack(spacing: 8) {
                Circle().fill(state.isRecording ? .red : .green).frame(width: 10, height: 10)
                Text(state.isRecording ? "Grabando… Pulsa la hotkey para parar" : "Listo. Pulsa la hotkey para empezar")
            }
            Text(state.status).font(.caption).foregroundStyle(.secondary)

            Form {
                LabeledContent("Hotkey") { Text("⌘ ⌥ Space (por defecto)") }
                LabeledContent("Binario Whisper") {
                    TextField("\(NSHomeDirectory())/bin/whisper-cli", text: $state.whisperBinaryPath)
                        .textFieldStyle(.roundedBorder).font(.caption)
                }
                LabeledContent("Modelo GGUF") {
                    TextField("\(NSHomeDirectory())/Modelos/ggml-small.bin", text: $state.whisperModelPath)
                        .textFieldStyle(.roundedBorder).font(.caption)
                }
                LabeledContent("Idioma") {
                    TextField("es | auto | en…", text: $state.languageCode)
                        .textFieldStyle(.roundedBorder).font(.caption)
                }
            }.frame(maxWidth: 560)
        }
        .padding(20)
        .onAppear {
            // Expandir rutas con ~
            if state.whisperModelPath.hasPrefix("~") {
                state.whisperModelPath = (NSString(string: state.whisperModelPath).expandingTildeInPath)
            }
            if state.whisperBinaryPath.hasPrefix("~") {
                state.whisperBinaryPath = (NSString(string: state.whisperBinaryPath).expandingTildeInPath)
            }

            hotkey.onToggle = { [weak state] in
                guard let state else { return }
                if state.isRecording {
                    // parar
                    state.status = "Parando…"
                    recorder.stop { url in
                        Task {
                            do {
                                state.status = "Transcribiendo en local…"
                                let text = try await transcriber.transcribe(
                                    audioURL: url,
                                    whisperBinary: state.whisperBinaryPath,
                                    modelPath: state.whisperModelPath,
                                    language: state.languageCode
                                )
                                state.status = "Pegando…"
                                paster.paste(text: text)
                                state.status = "Listo"
                            } catch {
                                state.status = "Error: \(error.localizedDescription)"
                                paster.paste(text: "[Error transcribiendo: \(error.localizedDescription)]")
                            }
                        }
                    }
                    state.isRecording = false
                } else {
                    do {
                        try recorder.start()
                        state.isRecording = true
                        state.status = "Grabando…"
                        paster.beepStart()
                    } catch {
                        state.status = "Error al iniciar grabación: \(error.localizedDescription)"
                    }
                }
            }
        }
    }
}
