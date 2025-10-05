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
