import Foundation
import AppKit
import Carbon.HIToolbox

// Inserts text into whatever app is currently focused. Strategy: paste via the
// pasteboard (fast and reliable for any length), preserving and restoring the
// user's existing clipboard as faithfully as we can (every item, every type).
//
// Getting the synthetic Cmd V right is subtle: the push to talk modifier (e.g.
// Right Option) may still be physically or logically down when we post the paste,
// so we must post a clean Command only chord with no stray modifier bits, and give
// the target app a moment to receive focus and the clipboard a moment to settle.
// Electron apps like Slack are especially sensitive to both.

enum AutoTyper {


    static func insert(_ text: String, into targetApp: NSRunningApplication? = nil) {
        guard !text.isEmpty else { return }
        pasteViaClipboard(text, into: targetApp)
    }

    private static func pasteViaClipboard(_ text: String, into targetApp: NSRunningApplication?) {
        let pasteboard = NSPasteboard.general

        // Snapshot the full clipboard: every item, and every representation type
        // on each item (plain text plus RTF plus HTML, file URLs, images, and app
        // specific types). Saving only the first type per item silently degrades
        // rich content, so we capture them all and restore them all.
        let saved: [[NSPasteboard.PasteboardType: Data]] = pasteboard.pasteboardItems?.map { item in
            var reps: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) { reps[type] = data }
            }
            return reps
        } ?? []

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // Bring the original app back to the front so Cmd V lands in it, not in
        // Murmur's own window. Then give focus + clipboard a beat to settle.
        if let targetApp, !targetApp.isTerminated {
            targetApp.activate(options: [])
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            pressCommandV()

            // Restore the previous clipboard after the paste has been consumed.
            // Restore every item and every type we captured, not just the first,
            // so rich content (RTF, HTML, files, images) survives a dictation.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                pasteboard.clearContents()
                let items = saved.compactMap { reps -> NSPasteboardItem? in
                    guard !reps.isEmpty else { return nil }
                    let item = NSPasteboardItem()
                    for (type, data) in reps { item.setData(data, forType: type) }
                    return item
                }
                if !items.isEmpty {
                    pasteboard.writeObjects(items)
                }
            }
        }
    }

    private static func pressCommandV() {
        let src = CGEventSource(stateID: .combinedSessionState)

        // Post a Command key down first so the chord is unambiguous, then V down,
        // V up, Command up. Each event carries EXACTLY the Command flag and nothing
        // else, so a still held push to talk modifier cannot turn this into
        // Cmd+Option+V (which Slack would not treat as paste).
        let cmdDown = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_Command), keyDown: true)
        let vDown = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
        let vUp = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_Command), keyDown: false)

        cmdDown?.flags = .maskCommand
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand
        cmdUp?.flags = []

        let tap: CGEventTapLocation = .cghidEventTap
        cmdDown?.post(tap: tap)
        vDown?.post(tap: tap)
        vUp?.post(tap: tap)
        cmdUp?.post(tap: tap)
    }
}
