import Foundation

/// What the app should do with its drop-down in answer to one event (requirement C1).
public enum DropDownAction: Equatable, Sendable {
    /// Show the pad.
    case open
    /// Hide the pad.
    case close
    /// Leave it as it is.
    case none
}

/// Whether the menu bar drop-down is showing, and what each click does to it
/// (requirement C1, acceptance criterion 1).
///
/// Two events decide everything the criterion asks for: a click on the menu bar icon, and a
/// click somewhere else while the pad is open. This type owns that decision and nothing else
/// — no status item, no window, no view — which is what lets a test check "clicking the icon
/// opens the pad; clicking outside closes it" without a running app. `PadDropDown` reads the
/// ``DropDownAction`` this returns and carries it out on screen, so the answer a test checks
/// is the same answer the app acts on.
///
/// The state is only ever open or closed: the pad is either in front of the user or it is
/// not, and no third state (opening, closing, animating) changes what the next click means.
public struct DropDownController: Equatable, Sendable {

    /// Whether the pad is showing right now.
    public private(set) var isOpen: Bool

    public init(isOpen: Bool = false) {
        self.isOpen = isOpen
    }

    /// A click on the menu bar icon: opens the pad when it is hidden and closes it when it is
    /// showing, so one control does both and the pad is never trapped on screen.
    public mutating func handleIconClick() -> DropDownAction {
        isOpen = !isOpen
        return isOpen ? .open : .close
    }

    /// A click outside the pad while it is open closes it (acceptance criterion 1). Once the
    /// pad is closed there is nothing left to dismiss, so a second such click does nothing —
    /// clicks that arrive after the drop-down has gone must not open it again.
    public mutating func handleOutsideClick() -> DropDownAction {
        guard isOpen else { return .none }
        isOpen = false
        return .close
    }

    /// The system closed the drop-down by itself — `NSPopover` does this when its behaviour is
    /// `.transient` — so follow it rather than fight it. Idempotent: an already closed
    /// drop-down stays closed and the next icon click opens it again.
    public mutating func noteClosedBySystem() {
        isOpen = false
    }
}
