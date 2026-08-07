import Foundation
import AppKit
import Carbon.HIToolbox

// Global push to talk hotkey. Uses a CGEvent tap so we can detect the hotkey being
// held down and released even while another app is focused. Two modes:
//   - modifier only (default): hold a modifier such as right Option
//   - regular key: hold a specific key code
//
// Requires Accessibility permission (same permission we need to type into apps).

final class HotkeyManager {
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isDown = false

    private var keyCode: UInt16
    private var modifierOnly: Bool

    // Right Option raw key code is 61; its flag mask is used for modifier only mode.
    private let rightOptionMask: CGEventFlags = CGEventFlags(rawValue: 0x00000040)

    init(keyCode: UInt16, modifierOnly: Bool) {
        self.keyCode = keyCode
        self.modifierOnly = modifierOnly
    }

    func update(keyCode: UInt16, modifierOnly: Bool) {
        self.keyCode = keyCode
        self.modifierOnly = modifierOnly
    }

    func start() {
        let mask = (1 << CGEventType.keyDown.rawValue) |
                   (1 << CGEventType.keyUp.rawValue) |
                   (1 << CGEventType.flagsChanged.rawValue)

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
            return
        }
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if modifierOnly {
            guard type == .flagsChanged else { return }
            let held = event.flags.contains(rightOptionMask)
            if held && !isDown {
                isDown = true
                DispatchQueue.main.async { self.onKeyDown?() }
            } else if !held && isDown {
                isDown = false
                DispatchQueue.main.async { self.onKeyUp?() }
            }
        } else {
            let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            guard code == keyCode else { return }
            if type == .keyDown && !isDown {
                isDown = true
                DispatchQueue.main.async { self.onKeyDown?() }
            } else if type == .keyUp && isDown {
                isDown = false
                DispatchQueue.main.async { self.onKeyUp?() }
            }
        }
    }

    static func hasAccessibilityPermission(prompt: Bool) -> Bool {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        return AXIsProcessTrustedWithOptions(opts as CFDictionary)
    }
}
