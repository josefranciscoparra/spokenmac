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
