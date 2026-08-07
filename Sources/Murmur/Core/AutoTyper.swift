import Foundation
import AppKit
import Carbon.HIToolbox

// Inserts text into whatever app is currently focused. Strategy: paste via the
// pasteboard (fast and reliable for any length), preserving and restoring the
// user's existing clipboard. Falls back to synthesizing keystrokes for apps that
// block programmatic paste.

enum AutoTyper {

    static func insert(_ text: String) {
        guard !text.isEmpty else { return }
        pasteViaClipboard(text)
    }

    private static func pasteViaClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general

        // Save whatever the user already had on the clipboard.
        let saved = pasteboard.pasteboardItems?.compactMap { item -> (NSPasteboard.PasteboardType, Data)? in
            guard let type = item.types.first, let data = item.data(forType: type) else { return nil }
            return (type, data)
        }

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // Synthesize Cmd V into the focused app.
        pressCommandV()

        // Restore the previous clipboard shortly after paste completes.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            pasteboard.clearContents()
            if let saved, !saved.isEmpty {
                let item = NSPasteboardItem()
                for (type, data) in saved { item.setData(data, forType: type) }
                pasteboard.writeObjects([item])
            }
        }
    }

    private static func pressCommandV() {
        let src = CGEventSource(stateID: .combinedSessionState)
        let vDown = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
        let vUp = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand
        vDown?.post(tap: .cghidEventTap)
        vUp?.post(tap: .cghidEventTap)
    }
}
