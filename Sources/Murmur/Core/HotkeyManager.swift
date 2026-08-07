import Foundation
import AppKit
import Carbon.HIToolbox

// Global push to talk hotkey. Uses a CGEvent tap so we can detect the chosen key
// being held and released even while another app is focused. The user picks which
// modifier key to hold (right Option by default) from Settings.
//
// Requires Accessibility permission (same permission we need to type into apps).

final class HotkeyManager {
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isDown = false

    private var key: PushToTalkKey

    init(key: PushToTalkKey) {
        self.key = key
    }

    func update(key: PushToTalkKey) {
        self.key = key
        // Reset so a mode change does not leave us stuck mid press.
        isDown = false
    }

    /// Starts the global key tap. Returns false if the tap could not be created,
    /// which almost always means Accessibility permission is missing.
    @discardableResult
    func start() -> Bool {
        let mask = (1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
            manager.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }

        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )

        guard let eventTap else {
            NSLog("Murmur: failed to create event tap. Accessibility permission missing?")
            return false
        }
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        return true
    }

    private func handle(type: CGEventType, event: CGEvent) {
        guard type == .flagsChanged else { return }
        let held = key.isHeld(in: event)
        if held && !isDown {
            isDown = true
            DispatchQueue.main.async { self.onKeyDown?() }
        } else if !held && isDown {
            isDown = false
            DispatchQueue.main.async { self.onKeyUp?() }
        }
    }

    static func hasAccessibilityPermission(prompt: Bool) -> Bool {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        return AXIsProcessTrustedWithOptions(opts as CFDictionary)
    }
}
