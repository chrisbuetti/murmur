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
    private var settingsWindow: NSWindow?
    private var hudController: HUDController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // .regular shows Murmur in the Dock and app switcher.
        NSApp.setActivationPolicy(.regular)
        // Set the Dock icon from the bundled .icns so the real artwork shows even
        // if the macOS icon cache has not refreshed for this ad hoc build.
        if let iconURL = Bundle.main.url(forResource: "Murmur", withExtension: "icns"),
           let image = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = image
        }

        setupMainMenu()
        setupStatusItem()
        setupHotkey()
        observeState()
        hudController = HUDController(pipeline: pipeline, settings: settings)

        // Show onboarding only on the very first launch. After the user has been
        // through it once, we never force it again; they manage models and
        // permissions from Settings. This avoids the wizard reappearing every
        // launch if a model was not downloaded.
        let onboarded = UserDefaults.standard.bool(forKey: "didOnboard")
        if !onboarded {
            showOnboarding()
        } else {
            requestPermissions()
        }
    }

    // Opt in to secure coding for restorable state. Without this, macOS logs a
    // warning on launch; returning true silences it and is the recommended modern
    // behavior.
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // Clicking the Dock icon (with no windows open) opens Settings, so the Dock
    // icon feels useful like a normal app rather than doing nothing.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openSettings()
        }
        return true
    }

    // Keep Murmur running when its windows are closed; it lives in the menu bar
    // and Dock, so closing Settings should not quit the app.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // Builds the top of screen menu bar (the "Murmur" menu next to the Apple
    // logo, plus a standard Edit menu). Without this, a .regular app shows an
    // empty default menu. The Edit menu matters because the settings window has
    // text fields, and Cut/Copy/Paste/Select All need the standard responder
    // actions wired to first responder (nil target) to work.
    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App menu (title comes from the process name, shows as "Murmur").
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(withTitle: "About Murmur",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings...",
                                      action: #selector(openSettings),
                                      keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        let relaunchItem = NSMenuItem(title: "Relaunch Murmur",
                                      action: #selector(relaunch),
                                      keyEquivalent: "")
        relaunchItem.target = self
        appMenu.addItem(relaunchItem)
        appMenu.addItem(.separator())

        appMenu.addItem(withTitle: "Hide Murmur",
                        action: #selector(NSApplication.hide(_:)),
                        keyEquivalent: "h")
        let hideOthers = NSMenuItem(title: "Hide Others",
                                    action: #selector(NSApplication.hideOtherApplications(_:)),
                                    keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(withTitle: "Show All",
                        action: #selector(NSApplication.unhideAllApplications(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Murmur",
                                  action: #selector(quit),
                                  keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)

        // Edit menu so text editing shortcuts work in the settings fields.
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = mainMenu
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = Self.menuBarIcon()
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
        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        // Relaunch is handy after granting Accessibility to an ad hoc build.
        let relaunchItem = NSMenuItem(title: "Relaunch Murmur", action: #selector(relaunch), keyEquivalent: "r")
        relaunchItem.target = self
        menu.addItem(relaunchItem)
        // Quit uses our own method so the menu item validates and stays enabled.
        // (Targeting NSApplication.terminate directly at self would disable it,
        // since that selector does not exist on the AppDelegate.)
        let quitItem = NSMenuItem(title: "Quit Murmur", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        return menu
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    /// Relaunches the app. Useful after granting Accessibility, since ad hoc
    /// builds may not detect a fresh grant until a restart.
    @objc func relaunch() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = ["-n", path]
        // Give ourselves a beat to exit so the new instance starts cleanly.
        task.environment = ProcessInfo.processInfo.environment
        try? task.run()
        NSApp.terminate(nil)
    }

    private func requestPermissions() {
        AudioRecorder.requestPermission { granted in
            if !granted { NSLog("Murmur: microphone permission denied") }
        }
        // Check silently. Never pass prompt: true here, or macOS shows the
        // accessibility dialog on every launch, even when it is already granted
        // (ad hoc builds cannot always confirm their own grant). The prompt only
        // belongs in onboarding when the user explicitly asks to grant it.
        if !HotkeyManager.hasAccessibilityPermission(prompt: false) {
            NSLog("Murmur: accessibility not detected (may still work; ad hoc builds under report)")
        }
    }

    private func setupHotkey() {
        let hk = HotkeyManager(key: settings.pushToTalkKey)
        hk.onKeyDown = { [weak self] in self?.pipeline.begin() }
        hk.onKeyUp = { [weak self] in self?.pipeline.end() }
        let ok = hk.start()
        hotkey = hk

        // If the event tap could not be created, Accessibility is not granted to
        // this build. Prompt for it, then keep retrying to start the tap once the
        // user grants it, so dictation starts working without a relaunch.
        if !ok {
            NSLog("Murmur: hotkey tap failed, requesting Accessibility")
            permissions.requestAccessibility()
            startTapRetryLoop()
        }

        // Keep the hotkey in sync if the user rebinds it.
        settings.$pushToTalkKey
            .sink { [weak self] key in
                self?.hotkey?.update(key: key)
            }
            .store(in: &cancellables)
    }

    // Poll until the event tap can be created (i.e. Accessibility is granted),
    // then start it. Gives up after a couple of minutes.
    private func startTapRetryLoop() {
        var attempts = 0
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { timer in
            MainActor.assumeIsolated {
                attempts += 1
                if self.hotkey?.start() == true {
                    NSLog("Murmur: hotkey tap started after Accessibility grant")
                    timer.invalidate()
                } else if attempts > 60 {
                    timer.invalidate()
                }
            }
        }
    }

    private func observeState() {
        pipeline.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in self?.reflect(state) }
            .store(in: &cancellables)
    }

    private func reflect(_ state: PipelineState) {
        guard let button = statusItem?.button else { return }
        let label: String
        switch state {
        case .idle:
            button.image = Self.menuBarIcon()
            label = "idle"
        case .recording:
            button.image = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "Murmur")
            label = "recording"
        case .transcribing:
            button.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Murmur")
            label = "transcribing"
        case .error(let m):
            button.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Murmur")
            label = "error: \(m)"
        }
        button.image?.isTemplate = true
        if let statusMenuItem = statusItem?.menu?.item(withTag: 1) {
            statusMenuItem.title = "Murmur: \(label)"
        }
    }

    /// Loads the custom mic + M menu bar glyph from the bundle, falling back to an
    /// SF Symbol mic if it is missing.
    private static func menuBarIcon() -> NSImage? {
        if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            return image
        }
        return NSImage(systemSymbolName: "mic", accessibilityDescription: "Murmur")
    }

    @objc private func openSettings() {
        // Open our own AppKit hosted settings window directly. Relying on the
        // SwiftUI Settings scene is unreliable from a menu bar (accessory) app, so
        // we manage the window ourselves, the same way onboarding works.
        if let window = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let root = SettingsView()
            .environmentObject(settings)
            .environmentObject(pipeline)
            .environmentObject(models)
            .environmentObject(permissions)

        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Murmur Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 1120, height: 860))
        window.minSize = NSSize(width: 1040, height: 780)
        window.center()
        settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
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
