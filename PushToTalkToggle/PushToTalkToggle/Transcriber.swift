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
