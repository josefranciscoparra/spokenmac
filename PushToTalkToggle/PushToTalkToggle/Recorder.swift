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
