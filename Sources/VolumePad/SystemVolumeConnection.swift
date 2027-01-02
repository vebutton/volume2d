import Foundation

/// What the pad knows about the output device it is connected to (requirement C2).
///
/// Only ``connected(volume:)`` can be read or set. The other two are the states the pad has to
/// explain instead of failing quietly, which is what criterion 3 asks for; ``message`` is the
/// text it shows.
public enum SystemVolumeStatus: Equatable {

    /// The device has software volume control and reported `volume` at the last read.
    case connected(volume: Double)

    /// The device has no software volume control. `deviceName` is the name to put in the
    /// message, when the device has one.
    case noVolumeControl(deviceName: String?)

    /// There is no output device to control.
    case noOutputDevice

    /// Text for the pad to show in place of a working control, `nil` when the device is
    /// connected and needs no explanation.
    ///
    /// Each message names the problem and what to do about it: the point of criterion 3 is that
    /// an uncontrollable device is *visible*, not that the pad simply stops working.
    public var message: String? {
        switch self {
        case .connected:
            return nil
        case .noVolumeControl(let deviceName):
            return "\(deviceName ?? "The output device") has no software volume control. "
                + "Change the volume on the device itself."
        case .noOutputDevice:
            return "There is no output device. Connect one, then open the pad again."
        }
    }

    /// The volume the device reported, `nil` when there is nothing to read.
    public var volume: Double? {
        if case .connected(let volume) = self { return volume }
        return nil
    }
}

/// Connects a ``PadControl`` to an output device (requirement C2).
///
/// This is the seam between Epic B and system audio, written as package code so the menu bar app
/// can adopt it: an app hands it a device, feeds movements through ``handle(_:)`` and draws
/// ``control``. It does three things, one per acceptance criterion:
///
/// - **Applies what the pad reports.** When the control reports a volume, it is written to the
///   device (criterion 1).
/// - **Shows what the device has.** ``open()`` reads the device and seeds a ``PadControl`` with
///   that volume as its starting volume, and every opening reads again — media keys and Control
///   Center included (criterion 2). While the pad is open the device is also observed, so a
///   change made mid-look shows too.
/// - **Says when there is nothing to control.** If the device has no software volume control,
///   ``status`` becomes ``SystemVolumeStatus/noVolumeControl(deviceName:)``, its ``SystemVolumeStatus/message``
///   is what the pad shows, and nothing is ever written (criterion 3).
///
/// The device only ever arrives through ``SystemVolumeDevice``, so a test can connect a pad to a
/// fake and check all of this with no hardware (criterion 4).
///
/// The control instance is replaced whenever the pad opens onto a different volume (its starting
/// volume is fixed at initialisation), so read state from ``control`` and feed events through
/// ``handle(_:)`` rather than holding on to a control of your own. Sensitivity is carried across.
///
/// Like the device, a connection is expected to be used from one thread at a time.
public final class SystemVolumeConnection {

    /// The device the pad drives. Read-only here: the connection is what writes to it.
    public let device: SystemVolumeDevice

    /// The pad's control: the volume and sensitivity to draw, and what ``handle(_:)`` feeds.
    public private(set) var control: PadControl

    /// What the device said at the last read, `nil` before the pad has ever opened.
    public private(set) var status: SystemVolumeStatus?

    /// Whether the pad is open. Events fed in while it is closed move the pad but never touch
    /// the device.
    public private(set) var isOpen = false

    /// The volume to display whenever it changes: the pad moved, the device changed outside the
    /// pad, or the pad opened. Note the connection applies pad volumes to the device itself, so
    /// a caller only has to draw.
    public var onVolumeChange: ((Double) -> Void)?

    /// Called whenever ``status`` changes between a working control and a message, so the pad can
    /// show or hide ``SystemVolumeStatus/message``. Not called again for a new volume inside
    /// ``SystemVolumeStatus/connected(volume:)``: that is what ``onVolumeChange`` is for.
    public var onStatusChange: ((SystemVolumeStatus) -> Void)?

    /// Called when the device refused a volume. ``SystemVolumeError/noVolumeControl`` also moves
    /// ``status`` to ``SystemVolumeStatus/noVolumeControl(deviceName:)``, because a device that
    /// refuses is exactly the case criterion 3 is about; other errors are reported only.
    public var onError: ((any Error) -> Void)?

    /// Called with the new sensitivity position when the pad changes it. Forwarded from the
    /// control, so it survives the control being replaced when the pad reopens.
    public var onSensitivityChange: ((Double) -> Void)?

    /// Two volumes this close are the same level: reading back a value we just wrote, on a
    /// device that quantises its scalar, should not be taken for someone else's change.
    private static let volumeTolerance = 0.0001

    /// Creates a connection to a device. Nothing is read or written until ``open()``.
    ///
    /// - Parameters:
    ///   - device: the output device, or a stand-in for one (``SystemVolumeDevice``).
    ///   - sensitivityPosition: the pad's starting sensitivity, 0 = left edge, 1 = right edge.
    public init(device: SystemVolumeDevice, sensitivityPosition: Double = 0.5) {
        self.device = device
        self.control = PadControl(volume: 0, sensitivityPosition: sensitivityPosition)
        wire(control)
    }

    /// Opens the pad: reads the device, makes that reading the control's starting volume, and
    /// starts noticing changes made elsewhere. Returns what was read, so a caller can draw the
    /// message immediately when there is one.
    ///
    /// Every opening reads again, which is what makes a volume change made with the media keys or
    /// in Control Center appear on the pad (criterion 2). Opening never writes to the device.
    @discardableResult
    public func open() -> SystemVolumeStatus {
        let reading = read()
        apply(reading)
        isOpen = true
        device.startObservingVolumeChanges { [weak self] in self?.deviceMayHaveChanged() }
        return reading
    }

    /// Closes the pad: stops watching the device and ends any gesture in progress, leaving the
    /// pad's level where it is. The next ``open()`` reads afresh.
    public func close() {
        isOpen = false
        device.stopObservingVolumeChanges()
        control.reset()
    }

    /// Feeds one movement to the control. A volume it reports is applied to the device; a
    /// sensitivity change is not, and reports no volume (B2's rules are unchanged here). While the
    /// pad is closed the control still moves, but nothing is written to the device.
    public func handle(_ event: MovementEvent) {
        control.handle(event)
    }

    // MARK: - Reading and writing the device

    /// Asks the device where it stands. Nothing is written and nothing is remembered.
    private func read() -> SystemVolumeStatus {
        switch device.capability {
        case .noOutputDevice:
            return .noOutputDevice
        case .noSoftwareControl:
            return .noVolumeControl(deviceName: device.name)
        case .software:
            // The device is the authority on its own volume, so its reading is taken as the
            // level to show; only the range is enforced here.
            return .connected(volume: min(max(device.volume, 0), 1))
        }
    }

    /// Applies a freshly read status: moves the pad to where the device is and tells the caller.
    /// A device that cannot be read leaves the pad where it was, since its level is unknown.
    private func apply(_ newStatus: SystemVolumeStatus) {
        if let volume = newStatus.volume, abs(volume - control.volume) >= Self.volumeTolerance {
            seedControl(volume: volume)
        }
        setStatus(newStatus)
    }

    /// Writes a volume the pad reported to the device (criterion 1).
    private func controlReported(_ volume: Double) {
        onVolumeChange?(volume)
        guard isControllable else { return } // criterion 3: nothing to set, and nothing is set
        do {
            try device.setVolume(volume)
        } catch let error as SystemVolumeError {
            onError?(error)
            if error == .noVolumeControl {
                setStatus(.noVolumeControl(deviceName: device.name))
            }
            return
        } catch {
            onError?(error)
            return
        }
        setStatus(.connected(volume: volume))
    }

    /// The device says its volume may have changed outside the pad. Re-read it rather than
    /// trusting the device's account of what changed, and never write anything back.
    private func deviceMayHaveChanged() {
        guard isOpen else { return }
        apply(read())
    }

    /// Whether the pad is open onto a device that can be set. A closed pad never writes: the
    /// popover is gone, so a stray event must not move the system volume.
    private var isControllable: Bool {
        guard isOpen, case .connected = status else { return false }
        return true
    }

    // MARK: - Keeping the caller told

    /// Replaces the control with one at `volume`, keeping the sensitivity the user last set.
    private func seedControl(volume: Double) {
        let newControl = PadControl(volume: volume, sensitivityPosition: control.sensitivityPosition)
        control = newControl
        wire(newControl)
        onVolumeChange?(volume)
    }

    /// Installs the connection's handlers on a control, so a control that arrives later (on a
    /// reopen) is wired the same as the first one.
    private func wire(_ control: PadControl) {
        control.onVolumeChange = { [weak self] volume in self?.controlReported(volume) }
        control.onSensitivityChange = { [weak self] position in self?.onSensitivityChange?(position) }
    }

    /// Records a status and tells the caller only when the answer to "is there a control here, or
    /// a message?" changed — a new volume in the connected case is not news to the UI beyond
    /// ``onVolumeChange``.
    private func setStatus(_ newStatus: SystemVolumeStatus) {
        let previous = status
        status = newStatus
        if previous == nil || previous?.message != newStatus.message {
            onStatusChange?(newStatus)
        }
    }
}
