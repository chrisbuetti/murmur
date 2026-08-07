import SwiftUI
import AppKit

// Entry point. Murmur shows in the Dock like a normal app and also keeps a menu
// bar icon. We use a classic AppKit entry point instead of the SwiftUI App
// lifecycle because the app manages its own windows (onboarding and settings)
// directly through the AppDelegate. The SwiftUI Settings scene is unreliable to
// open from a status item, so we avoid it entirely.
//
// Top level code in main.swift runs on the main thread, so it is safe to build
// the main actor isolated AppDelegate here.

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // .regular shows Murmur in the Dock and app switcher (like Wispr Flow).
    app.setActivationPolicy(.regular)
    // Keep a strong reference so the delegate is not deallocated.
    objc_setAssociatedObject(app, "murmurDelegate", delegate, .OBJC_ASSOCIATION_RETAIN)
    app.run()
}
