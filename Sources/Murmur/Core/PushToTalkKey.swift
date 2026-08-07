import Foundation
import Carbon.HIToolbox

// The set of keys a user can pick as their push to talk (hold to dictate) key.
// Focused on modifier keys because they rarely conflict with normal typing. Each
// case knows how to detect itself from a CGEvent: modifiers are detected by their
// device dependent flag bit (so we can tell left from right), Fn by its own flag.

enum PushToTalkKey: String, CaseIterable, Codable, Identifiable {
    case rightOption
    case leftOption
    case rightCommand
    case leftCommand
    case rightControl
    case leftControl
    case rightShift
    case function

    var id: String { rawValue }

    /// Friendly name for the picker.
    var label: String {
        switch self {
        case .rightOption: return "Right Option (⌥)"
        case .leftOption: return "Left Option (⌥)"
        case .rightCommand: return "Right Command (⌘)"
        case .leftCommand: return "Left Command (⌘)"
        case .rightControl: return "Right Control (⌃)"
        case .leftControl: return "Left Control (⌃)"
        case .rightShift: return "Right Shift (⇧)"
        case .function: return "Fn (Globe)"
        }
    }

    /// A short glyph for the "done" hint and the settings summary.
    var glyph: String {
        switch self {
        case .rightOption: return "right ⌥"
        case .leftOption: return "left ⌥"
        case .rightCommand: return "right ⌘"
        case .leftCommand: return "left ⌘"
        case .rightControl: return "right ⌃"
        case .leftControl: return "left ⌃"
        case .rightShift: return "right ⇧"
        case .function: return "fn"
        }
    }

    // The overall CGEventFlags mask (e.g. .maskAlternate) telling us the modifier
    // family is active. Used together with the device dependent bit below.
    private var flagMask: CGEventFlags {
        switch self {
        case .rightOption, .leftOption: return .maskAlternate
        case .rightCommand, .leftCommand: return .maskCommand
        case .rightControl, .leftControl: return .maskControl
        case .rightShift: return .maskShift
        case .function: return .maskSecondaryFn
        }
    }

    // Device dependent bit that distinguishes left vs right for a modifier. These
    // are the standard NX device dependent masks used by macOS.
    private var deviceBit: UInt64? {
        switch self {
        case .rightShift: return 0x0004        // NX_DEVICERSHIFTKEYMASK
        case .leftControl: return 0x0001       // NX_DEVICELCTLKEYMASK
        case .rightControl: return 0x2000      // NX_DEVICERCTLKEYMASK
        case .leftOption: return 0x0020        // NX_DEVICELALTKEYMASK
        case .rightOption: return 0x0040       // NX_DEVICERALTKEYMASK
        case .leftCommand: return 0x0008       // NX_DEVICELCMDKEYMASK
        case .rightCommand: return 0x0010      // NX_DEVICERCMDKEYMASK
        case .function: return nil             // Fn has no left/right split
        }
    }

    /// Is this key currently held, given a flagsChanged event?
    func isHeld(in event: CGEvent) -> Bool {
        let flags = event.flags
        guard flags.contains(flagMask) else { return false }
        // Fn: the family flag alone is enough.
        guard let bit = deviceBit else { return true }
        // For modifiers, also confirm the correct left/right device bit is set.
        return (flags.rawValue & bit) == bit
    }
}
