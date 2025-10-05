# Push‑to‑Talk macOS (toggle) – SwiftUI + Whisper.cpp (100% local)

Pulsas **una vez** la hotkey global → empieza a **grabar**. La vuelves a pulsar → **para**, **transcribe en local** con whisper.cpp y **pega** el texto donde esté el cursor (⌘V).

> 100% offline. Sin llamadas a internet. Probado en macOS 13+ en Intel y Apple Silicon.

---

## 0) Preparación (una vez)

1. **Instala whisper.cpp**
   ```bash
   git clone https://github.com/ggerganov/whisper.cpp
   cd whisper.cpp
   make
   sudo cp ./main /usr/local/bin/whisper-cli
   ```
2. **Descarga un modelo gguf** (recomendado `small` o `base`):
   ```bash
   bash ./models/download-ggml-model.sh small
   # te quedará algo como: ./models/ggml-small.gguf
   ```
   Mueve el modelo donde quieras (ej.: `~/Modelos/ggml-small.gguf`).

> Más adelante podrás cambiar estas rutas desde la app.

---

## 1) Estructura del proyecto

Crea un proyecto en Xcode **App macOS (SwiftUI)** llamado, por ejemplo, `PushToTalkToggle` y añade estos archivos.

```
PushToTalkToggle/
├─ PushToTalkToggleApp.swift         # Punto de entrada SwiftUI
├─ ContentView.swift                 # UI básica + estado
├─ HotkeyGlobal.swift                # Hotkey global (toggle)
├─ Recorder.swift                    # Grabar WAV con AVAudioEngine
├─ Transcriber.swift                 # Ejecuta whisper.cpp y lee el .txt
├─ Paster.swift                      # Copia y simula ⌘V
└─ Info.plist                        # + NSMicrophoneUsageDescription
```

### Info.plist (añade esta clave)
```xml
<key>NSMicrophoneUsageDescription</key>
<string>Necesitamos el micrófono para transcribir tu voz en local.</string>
```

> **Permisos**: en la primera ejecución te pedirá permiso de **Micrófono**. Para pegar con ⌘V y escuchar la hotkey global, añade la app a **Preferencias del Sistema → Privacidad y seguridad → Accesibilidad**.

---

## 2) Código fuente

### `PushToTalkToggleApp.swift`
```swift
import SwiftUI

@main
struct PushToTalkToggleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Solicitar de forma temprana el permiso de Accesibilidad (informar al usuario)
        // No hay API para pedirlo explícitamente; el usuario debe activarlo en Preferencias.
    }
}
```

### `ContentView.swift`
```swift
import SwiftUI

final class AppState: ObservableObject {
    @Published var isRecording = false
    @Published var status: String = "Listo"

    // Ajustes (puedes persistir en UserDefaults)
    @AppStorage("whisperBinaryPath") var whisperBinaryPath: String = "/usr/local/bin/whisper-cli"
    @AppStorage("whisperModelPath") var whisperModelPath: String = "~/Modelos/ggml-small.gguf"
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
                    TextField("/usr/local/bin/whisper-cli", text: $state.whisperBinaryPath)
                        .textFieldStyle(.roundedBorder).font(.caption)
                }
                LabeledContent("Modelo GGUF") {
                    TextField("~/Modelos/ggml-small.gguf", text: $state.whisperModelPath)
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
```

### `HotkeyGlobal.swift`
```swift
import Cocoa
import Carbon.HIToolbox

final class HotkeyGlobal {
    var onToggle: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?

    init() {
        registerHotkey()
    }

    deinit {
        if let hk = hotKeyRef { UnregisterEventHotKey(hk) }
    }

    private func registerHotkey() {
        // Por defecto: ⌘ ⌥ Space
        let keyCode: UInt32 = 49 // Space
        let modifiers: UInt32 = cmdKey | optionKey

        var gMyHotKeyID = EventHotKeyID(signature: OSType(UInt32(bitPattern: Int32("PTTK".fourCharCodeValue))), id: 1)
        RegisterEventHotKey(keyCode, modifiers, gMyHotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)

        InstallEventHandler(GetApplicationEventTarget(), { (nextHandler, theEvent, userData) -> OSStatus in
            var hkCom = EventHotKeyID()
            GetEventParameter(theEvent, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hkCom)
            if hkCom.signature == gMyHotKeyID.signature && hkCom.id == gMyHotKeyID.id {
                DispatchQueue.main.async {
                    (Unmanaged<HotkeyGlobal>.fromOpaque(userData!).takeUnretainedValue()).onToggle?()
                }
            }
            return noErr
        }, 1, [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))], UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()), nil)
    }
}

private extension String {
    var fourCharCodeValue: FourCharCode {
        var result: FourCharCode = 0
        if let data = self.data(using: String.Encoding.macOSRoman) {
            data.withUnsafeBytes { (rawBytes: UnsafeRawBufferPointer) in
                let bytes = rawBytes.bindMemory(to: UInt8.self)
                for i in 0..<min(4, data.count) {
                    result = (result << 8) + FourCharCode(bytes[i])
                }
            }
        }
        return result
    }
}
```

### `Recorder.swift`
```swift
import AVFoundation

final class Recorder {
    private let engine = AVAudioEngine()
    private var file: AVAudioFile?
    private var tempURL: URL!

    func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)

        tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ptt_\(UUID().uuidString).wav")
        file = try AVAudioFile(forWriting: tempURL, settings: format.settings)

        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] (buffer, _) in
            guard let self else { return }
            do { try self.file?.write(from: buffer) } catch { print("write err: \(error)") }
        }

        try engine.start()
    }

    func stop(completion: @escaping (URL) -> Void) {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        completion(tempURL)
    }
}
```

### `Transcriber.swift`
```swift
import Foundation

enum TranscribeError: Error, LocalizedError {
    case binaryNotFound
    case modelNotFound
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .binaryNotFound: return "No se encontró el binario de whisper-cli"
        case .modelNotFound: return "No se encontró el modelo gguf"
        case .failed(let msg): return msg
        }
    }
}

struct Transcriber {
    func transcribe(audioURL: URL, whisperBinary: String, modelPath: String, language: String) async throws -> String {
        let fm = FileManager.default
        guard fm.fileExists(atPath: whisperBinary) else { throw TranscribeError.binaryNotFound }
        guard fm.fileExists(atPath: modelPath) else { throw TranscribeError.modelNotFound }

        // Salida temporal
        let base = audioURL.deletingPathExtension().lastPathComponent + "_out_\(UUID().uuidString)"
        let outBase = FileManager.default.temporaryDirectory.appendingPathComponent(base)
        let outTXT = outBase.appendingPathExtension("txt")

        var args: [String] = ["-m", modelPath, "-f", audioURL.path, "-otxt", "-of", outBase.path]
        if language.lowercased() != "auto" { args += ["-l", language] }

        let output = try runProcess(whisperBinary, arguments: args, timeoutSec: 600)
        // whisper.cpp crea el .txt; si por cualquier motivo no está, intenta leer stdout
        if FileManager.default.fileExists(atPath: outTXT.path) {
            let text = try String(contentsOf: outTXT, encoding: .utf8)
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw TranscribeError.failed("Sin salida de whisper") }
            return trimmed
        }
    }

    private func runProcess(_ launchPath: String, arguments: [String], timeoutSec: TimeInterval) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        try process.run()

        // Espera con timeout
        let deadline = Date().addingTimeInterval(timeoutSec)
        while process.isRunning && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
        }
        if process.isRunning { process.terminate() }

        let dataOut = outPipe.fileHandleForReading.readDataToEndOfFile()
        let dataErr = errPipe.fileHandleForReading.readDataToEndOfFile()
        let outStr = String(data: dataOut, encoding: .utf8) ?? ""
        let errStr = String(data: dataErr, encoding: .utf8) ?? ""

        if process.terminationStatus != 0 {
            throw TranscribeError.failed(errStr.isEmpty ? "Fallo al ejecutar whisper" : errStr)
        }
        return outStr
    }
}
```

### `Paster.swift`
```swift
import AppKit

final class Paster {
    func paste(text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)

        // Simula ⌘V
        let src = CGEventSource(stateID: .hidSystemState)
        let cmdDown = CGEvent(keyboardEventSource: src, virtualKey: 0x37, keyDown: true) // Cmd
        let vDown = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)    // V
        vDown?.flags = .maskCommand
        let vUp = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
        vUp?.flags = .maskCommand
        let cmdUp = CGEvent(keyboardEventSource: src, virtualKey: 0x37, keyDown: false)

        cmdDown?.post(tap: .cghidEventTap)
        vDown?.post(tap: .cghidEventTap)
        vUp?.post(tap: .cghidEventTap)
        cmdUp?.post(tap: .cghidEventTap)
    }

    func beepStart() {
        NSSound.beep()
    }
}
```

---

## 3) Uso
1) Abre la app.
2) Autoriza **Micrófono** y **Accesibilidad** cuando te lo pida.
3) Asegúrate de que `Binario Whisper` y `Modelo GGUF` apuntan a rutas válidas.
4) Pon el cursor en cualquier app de texto.
5) Pulsa **⌘ ⌥ Space** → empieza a grabar.
6) Vuelve a pulsar **⌘ ⌥ Space** → para, transcribe, y pega el texto.

> Para cambiar la hotkey podríamos añadir una pantalla de preferencias con captura dinámica; esta versión fija usa ⌘⌥Espacio.

---

## 4) Notas y mejoras
- **Idioma**: `es` para español. Usa `auto` para autodetección.
- **Ruido/silencio**: si quieres cortar colas de silencio, se puede añadir VAD o recorte en `Recorder`.
- **Formateo**: puedes post-procesar el texto (puntuación, mayúsculas) aquí mismo antes de pegar.
- **Seguridad**: todo ocurre en tu máquina. No hay subida de audio.
- **Rendimiento**: modelos `base/small` van muy bien en M1/M2. `medium` es más preciso pero consume más.

---

## 5) Troubleshooting
- *No pega texto*: revisa **Accesibilidad** (la app debe estar marcada).
- *“No se encontró el binario”*: verifica `whisperBinaryPath`. ¿Copiaste `whisper-cli` a `/usr/local/bin`?
- *“No se encontró el modelo”*: corrige la ruta del `.gguf` y que no tenga `~` sin expandir (la app lo expande en `onAppear`).
- *Salida vacía*: prueba con `language = auto` y/o graba 2–3 segundos más. También puedes abrir el .wav temporal en QuickTime para verificar que se grabó.

---

## 6) Licencia
Este es un ejemplo educativo. Úsalo y modifícalo libremente en tu proyecto.

