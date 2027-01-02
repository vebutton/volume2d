import Foundation

/// What an output device allows the pad to do about volume (requirement C2).
///
/// The three states are what the pad has to be able to tell apart: a device it can control, a
/// device it cannot (criterion 3) and no device at all. Anything the pad cannot do gets a
/// message, never a silent failure.
public enum SystemVolumeCapability: Equatable, Sendable {

    /// The device has software volume control: its level can be read and set.
    case software

    /// The device's level cannot be changed in software — a monitor with its own volume knob,
    /// a fixed-level optical or HDMI output, a device whose level CoreAudio reports but will
    /// not accept. The pad must say so (criterion 3).
    case noSoftwareControl

    /// There is no default output device to talk to, or it could not be identified.
    case noOutputDevice
}

/// Why a volume could not be applied to a device (requirement C2).
public enum SystemVolumeError: Error, Equatable {

    /// The device has no software volume control. The pad shows its message instead of
    /// failing quietly.
    case noVolumeControl

    /// There is no default output device to set.
    case noOutputDevice

    /// The audio system refused the request. `code` is the raw status from the audio API
    /// (`OSStatus` on macOS), kept as a plain number so this type stays platform-neutral.
    case systemFailure(code: Int)
}

/// An output device whose volume the pad reads and sets (requirement C2).
///
/// This protocol is the whole boundary between the pad and system audio: nothing in the package
/// touches the audio system except through it, which is what lets every C2 test run against a
/// fake device with no hardware involved (acceptance criterion 4). ``CoreAudioSystemVolumeDevice``
/// is the macOS implementation; a test supplies its own conformer.
///
/// A device is expected to be used from one thread at a time — the main thread in the menu bar
/// app. Conforming objects do not have to be thread-safe, and ``startObservingVolumeChanges(_:)``
/// is expected to deliver its callback on that same thread.
public protocol SystemVolumeDevice: AnyObject {

    /// The device's name as the user would know it, for the message in the no-volume-control
    /// state. Default: `nil`, and the message falls back to a generic subject.
    var name: String? { get }

    /// What this device allows: see ``SystemVolumeCapability``.
    var capability: SystemVolumeCapability { get }

    /// The volume the device currently has, 0…1, read from the device (not from a cache, or
    /// changes made by media keys would never show).
    ///
    /// Only meaningful while ``capability`` is ``SystemVolumeCapability/software``; a
    /// connection never reads it otherwise. Return 0 when there is nothing to read.
    var volume: Double { get }

    /// Applies a volume to the device. The value is already clamped to 0…1.
    ///
    /// - Throws: ``SystemVolumeError/noVolumeControl`` if the device turns out to have no
    ///   software volume control, or another ``SystemVolumeError`` if the audio system refused.
    func setVolume(_ volume: Double) throws

    /// Starts noticing volume changes made outside the pad — media keys, Control Center,
    /// another app, or the default output device changing.
    ///
    /// `onChange` says only "look again": the connection re-reads ``capability`` and ``volume``
    /// rather than trusting a value passed from here, so a conformer never has to work out what
    /// changed. Called once per pad opening; a conformer that is already observing may ignore a
    /// repeat call. Default: does nothing, for devices that cannot report changes — the
    /// connection still re-reads on every opening, which is where criterion 2 is satisfied.
    func startObservingVolumeChanges(_ onChange: @escaping () -> Void)

    /// Stops observing; the opposite of ``startObservingVolumeChanges(_:)``.
    /// Default: does nothing.
    func stopObservingVolumeChanges()
}

public extension SystemVolumeDevice {

    /// Devices need not have a name; the no-volume-control message then names no device.
    var name: String? { nil }

    /// The question the pad actually asks: can this device's volume be set at all?
    var hasVolumeControl: Bool { capability == .software }

    /// Not every device can report changes; the connection re-reads on opening regardless.
    func startObservingVolumeChanges(_ onChange: @escaping () -> Void) {}

    /// Paired with the default no-op ``startObservingVolumeChanges(_:)``.
    func stopObservingVolumeChanges() {}
}
