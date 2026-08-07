import SwiftUI
import AppKit

// Entry point. Murmur is a menu bar (accessory) app: no dock icon, lives in the
// status bar. The AppDelegate wires up the hotkey listener, recorder, and the
// dictation pipeline.

@main
struct MurmurApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Settings window. Opened from the menu bar item.
        Settings {
            SettingsView()
                .environmentObject(appDelegate.settings)
                .environmentObject(appDelegate.pipeline)
                .environmentObject(appDelegate.models)
                .environmentObject(appDelegate.permissions)
        }
    }
}
