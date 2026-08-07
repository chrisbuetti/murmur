import Foundation
import AppKit
import SwiftUI
import Combine

// Wires everything together and manages the menu bar item. As an accessory app
// (LSUIElement), Murmur has no dock icon and lives entirely in the menu bar.

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let permissions = PermissionsManager()
    let models = ModelManager()
    lazy var pipeline = DictationPipeline(settings: settings)

    private var statusItem: NSStatusItem?
    private var hotkey: HotkeyManager?
    private var cancellables = Set<AnyCancellable>()
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupHotkey()
        observeState()

        // Show onboarding on first launch or if no model is installed yet, so the
        // user never has to touch a terminal to get going.
        let onboarded = UserDefaults.standard.bool(forKey: "didOnboard")
        if !onboarded || models.installed.isEmpty {
            showOnboarding()
        } else {
            requestPermissions()
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Murmur")
        item.button?.image?.isTemplate = true
        item.menu = buildMenu()
        statusItem = item
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let status = NSMenuItem(title: "Murmur: idle", action: nil, keyEquivalent: "")
        status.tag = 1
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Murmur", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        return menu
    }

    private func requestPermissions() {
        AudioRecorder.requestPermission { granted in
            if !granted { NSLog("Murmur: microphone permission denied") }
        }
        if !HotkeyManager.hasAccessibilityPermission(prompt: true) {
            NSLog("Murmur: accessibility permission needed to type into apps")
        }
    }

    private func setupHotkey() {
        let hk = HotkeyManager(keyCode: settings.hotkeyKeyCode,
                               modifierOnly: settings.hotkeyIsModifierOnly)
        hk.onKeyDown = { [weak self] in self?.pipeline.begin() }
        hk.onKeyUp = { [weak self] in self?.pipeline.end() }
        hk.start()
        hotkey = hk

        // Keep the hotkey in sync if the user rebinds it.
        settings.$hotkeyKeyCode
            .combineLatest(settings.$hotkeyIsModifierOnly)
            .sink { [weak self] code, modOnly in
                self?.hotkey?.update(keyCode: code, modifierOnly: modOnly)
            }
            .store(in: &cancellables)
    }

    private func observeState() {
        pipeline.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in self?.reflect(state) }
            .store(in: &cancellables)
    }

    private func reflect(_ state: PipelineState) {
        guard let button = statusItem?.button else { return }
        let (symbol, label): (String, String)
        switch state {
        case .idle: (symbol, label) = ("mic", "idle")
        case .recording: (symbol, label) = ("mic.fill", "recording")
        case .transcribing: (symbol, label) = ("waveform", "transcribing")
        case .error(let m): (symbol, label) = ("exclamationmark.triangle", "error: \(m)")
        }
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Murmur")
        button.image?.isTemplate = true
        if let statusMenuItem = statusItem?.menu?.item(withTag: 1) {
            statusMenuItem.title = "Murmur: \(label)"
        }
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }

    // MARK: Onboarding

    private func showOnboarding() {
        let root = OnboardingView(onFinish: { [weak self] in
            self?.finishOnboarding()
        })
        .environmentObject(settings)
        .environmentObject(permissions)
        .environmentObject(models)

        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Welcome to Murmur"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.level = .floating
        onboardingWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "didOnboard")
        onboardingWindow?.close()
        onboardingWindow = nil
        permissions.refresh()
    }
}
