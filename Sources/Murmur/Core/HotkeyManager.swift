import Foundation
import AppKit
import Carbon.HIToolbox

// Global push to talk hotkey. Uses a CGEvent tap so we can detect the chosen key
// being held and released even while another app is focused. Requires
// Accessibility permission (same permission we need to type into apps).
//
// Robustness notes learned the hard way:
//  - macOS can silently DISABLE an event tap (timeout, user input, or when the
//    process is slow to service it). We listen for the disable events AND run a
//    heartbeat timer that re-enables the tap, so it never goes permanently dead.
//  - We keep the tap on a dedicated background run loop thread so a busy main
//    thread (transcription, UI) cannot starve event delivery.

final class HotkeyManager {
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapThread: Thread?
    private var heartbeat: Timer?
    private var isDown = false
    private var key: PushToTalkKey

    init(key: PushToTalkKey) {
        self.key = key
    }

    func update(key: PushToTalkKey) {
        self.key = key
        isDown = false
    }

    @discardableResult
    func start() -> Bool {
        // Spin up a dedicated thread that owns the tap and its run loop, so a busy
        // main thread (transcription, UI) cannot starve event delivery.
        let thread = Thread { [weak self] in
            guard let self else { return }
            guard self.installTap() else {
                NSLog("Murmur: failed to install hotkey tap (Accessibility not granted?)")
                return
            }
            // Heartbeat: re-enable the tap if macOS disabled it.
            let hb = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                guard let self, let tap = self.eventTap else { return }
                if !CGEvent.tapIsEnabled(tap: tap) {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
            }
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), hb, .commonModes)
            self.heartbeat = hb
            CFRunLoopRun()
        }
        thread.name = "com.murmur.hotkey"
        thread.start()
        tapThread = thread
        return true
    }

    private func installTap() -> Bool {
        let mask = (1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = manager.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
                return Unmanaged.passUnretained(event)
            }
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
