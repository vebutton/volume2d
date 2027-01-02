// The whole file is behind os(macOS) because CoreAudio is Apple-only. Package.swift names no
// platforms on purpose (Epic A's math must stay buildable off-Apple, and the views respect that
// with canImport(SwiftUI)); this is how the system-audio adapter respects it without pinning
// platforms. Everything else in the package reaches audio through SystemVolumeDevice only, so
// the package still builds and tests where this file is excluded.

#if os(macOS)

import CoreAudio
import Dispatch
import Foundation

/// The macOS output device the pad reads and sets: the system's **default output device**, via
/// CoreAudio (requirement C2).
///
/// **What is read and written.** ``SystemVolumeDevice/volume`` is CoreAudio's
/// `kAudioDevicePropertyVolumeScalar` at scope `kAudioObjectPropertyScopeOutput` — the device's
/// software volume on 0…1, the same number Control Center shows, not a hardware dB value. The
/// element is the **master** element (`kAudioObjectPropertyElementMain`) whenever the device
/// publishes it there, because one pad drives the whole device and a master scalar is the device's
/// own answer for "the volume". Not every device does publish one — some USB, Bluetooth and
/// DisplayPort devices only give per-channel scalars — so for those the volume is the **average of
/// the output channels** on the way in, and the same value written to **every** channel on the way
/// out. That averaging is a builder's choice: a device whose channels are deliberately unequal is
/// beyond v1, where per-device balance is out of scope (`docs/requirements.md`).
///
/// **Which device.** The default output device is looked up on every call rather than cached, so
/// switching output in the menu bar takes effect on the next read or write without reconnecting.
/// While observing, a listener on `kAudioHardwarePropertyDefaultOutputDevice` catches the same
/// switch and re-points the volume listener, so the pad follows along.
///
/// **Threads.** Reads, writes and `setVolume` are safe from any thread (CoreAudio's own calls are).
/// The observation bookkeeping is guarded by a lock, and change callbacks are delivered on the main
/// queue, so a pad using this device from the main thread gets told about changes the same way it
/// does everything else.
public final class CoreAudioSystemVolumeDevice: SystemVolumeDevice, @unchecked Sendable {

    /// Creates a device that talks to whatever the default output device is at the time of each
    /// call, so no setup or invalidation is needed.
    public init() {}

    // MARK: - SystemVolumeDevice

    public var name: String? {
        guard let device = Self.defaultOutputDevice() else { return nil }
        return Self.deviceName(device)
    }

    public var capability: SystemVolumeCapability {
        guard let device = Self.defaultOutputDevice() else { return .noOutputDevice }
        // A volume scalar that exists but cannot be written is not a control the pad has, so the
        // settable check is what decides, not merely the property's presence.
        return Self.volumeElements(device, settableOnly: true).isEmpty ? .noSoftwareControl : .software
    }

    public var volume: Double {
        guard let device = Self.defaultOutputDevice(), let value = Self.readVolume(device) else {
            return 0
        }
        return Double(value)
    }

    public func setVolume(_ volume: Double) throws {
        guard let device = Self.defaultOutputDevice() else { throw SystemVolumeError.noOutputDevice }
        let elements = Self.volumeElements(device, settableOnly: true)
        guard !elements.isEmpty else { throw SystemVolumeError.noVolumeControl }
        let value = Float32(min(max(volume, 0), 1))
        for element in elements {
            let status = Self.writeVolume(device, element: element, value: value)
            guard status == noErr else { throw SystemVolumeError.systemFailure(code: Int(status)) }
        }
    }

    public func startObservingVolumeChanges(_ onChange: @escaping () -> Void) {
        lock.lock()
        self.onChange = onChange
        let alreadyObserving = observing
        observing = true
        lock.unlock()
        guard !alreadyObserving else { return } // already watching; the new callback replaces it

        // The two blocks are stored so a matching remove call can hand back the same instance:
        // CoreAudio unregisters by block pointer.
        let volumeBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.publishChange()
        }
        // The default device itself changing (plugging something in, picking another output): move
        // the volume listener and tell the pad to read again.
        let systemBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self, self.isObserving else { return }
            self.observeVolumeOfDefaultDevice()
            self.publishChange()
        }

        lock.lock()
        volumeListener = volumeBlock
        systemListener = systemBlock
        lock.unlock()

        var address = Self.address(
            kAudioHardwarePropertyDefaultOutputDevice,
            scope: kAudioObjectPropertyScopeGlobal,
            element: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, systemBlock)
        observeVolumeOfDefaultDevice()
    }

    public func stopObservingVolumeChanges() {
        lock.lock()
        observing = false
        onChange = nil
        let volumeBlock = volumeListener
        let systemBlock = systemListener
        let device = observedDevice
        let elements = observedElements
        volumeListener = nil
        systemListener = nil
        observedDevice = 0
        observedElements = []
        lock.unlock()

        if let volumeBlock {
            for element in elements {
                var address = Self.volumeAddress(element: element)
                AudioObjectRemovePropertyListenerBlock(device, &address, .main, volumeBlock)
            }
        }
        if let systemBlock {
            var address = Self.address(
                kAudioHardwarePropertyDefaultOutputDevice,
                scope: kAudioObjectPropertyScopeGlobal,
                element: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject), &address, .main, systemBlock)
        }
    }

    // MARK: - Observation bookkeeping

    private let lock = NSLock()

    /// The caller's "look again" callback, called on the main queue.
    private var onChange: (() -> Void)?

    /// Whether the pad is watching right now.
    private var observing = false

    /// The stored blocks: handing the same instance to the remove call is what unregisters.
    private var volumeListener: AudioObjectPropertyListenerBlock?
    private var systemListener: AudioObjectPropertyListenerBlock?

    /// What the volume listener is currently registered with, and for which elements.
    private var observedDevice: AudioDeviceID = 0
    private var observedElements: [AudioObjectPropertyElement] = []

    private var isObserving: Bool {
        lock.lock()
        defer { lock.unlock() }
        return observing
    }

    /// Points the volume listener at whatever device is the default output right now.
    private func observeVolumeOfDefaultDevice() {
        let device = Self.defaultOutputDevice() ?? 0

        lock.lock()
        let previousDevice = observedDevice
        let previousElements = observedElements
        let listener = volumeListener
        lock.unlock()
        guard let listener else { return }

        if previousDevice != 0, previousDevice != device {
            for element in previousElements {
                var address = Self.volumeAddress(element: element)
                AudioObjectRemovePropertyListenerBlock(previousDevice, &address, .main, listener)
            }
        }
        guard device != 0, device != previousDevice else { return }

        let elements = Self.volumeElements(device, settableOnly: false)
        for element in elements {
            var address = Self.volumeAddress(element: element)
            AudioObjectAddPropertyListenerBlock(device, &address, .main, listener)
        }
        lock.lock()
        observedDevice = device
        observedElements = elements
        lock.unlock()
    }

    /// Passes "the device may have changed" on to the caller. Already running on the main queue:
    /// the listener blocks were registered with `.main`.
    private func publishChange() {
        lock.lock()
        let callback = onChange
        lock.unlock()
        callback?()
    }

    // MARK: - CoreAudio plumbing

    /// How far the per-channel fallback probes for a software volume. Wider than any real output
    /// device (7.1 surround is eight channels) so nothing is missed, and cheap: one call per
    /// element, and only for a device with no master scalar.
    private static let maximumProbedChannels = 32

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        element: AudioObjectPropertyElement
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    /// The address of the software volume for one element of the output side.
    private static func volumeAddress(element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        address(
            kAudioDevicePropertyVolumeScalar,
            scope: kAudioObjectPropertyScopeOutput,
            element: element
        )
    }

    /// The current default output device, or `nil` when the machine has none.
    private static func defaultOutputDevice() -> AudioDeviceID? {
        var address = address(
            kAudioHardwarePropertyDefaultOutputDevice,
            scope: kAudioObjectPropertyScopeGlobal,
            element: kAudioObjectPropertyElementMain
        )
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device
        ) == noErr, device != AudioObjectID(kAudioObjectUnknown) else { return nil }
        return device
    }

    /// The device's user-visible name, or `nil` if it will not say. Retained per CoreAudio's
    /// ownership rule for `kAudioObjectPropertyName`.
    private static func deviceName(_ device: AudioObjectID) -> String? {
        var address = address(
            kAudioObjectPropertyName,
            scope: kAudioObjectPropertyScopeGlobal,
            element: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name) == noErr,
            let retained = name?.takeRetainedValue()
        else {
            return nil
        }
        return retained as String
    }

    private static func hasVolumeProperty(_ device: AudioObjectID, element: AudioObjectPropertyElement) -> Bool {
        var address = volumeAddress(element: element)
        return AudioObjectHasProperty(device, &address)
    }

    private static func isVolumeSettable(_ device: AudioObjectID, element: AudioObjectPropertyElement) -> Bool {
        var address = volumeAddress(element: element)
        var settable = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(device, &address, &settable) == noErr else { return false }
        return settable.boolValue
    }

    /// The elements that carry the device's volume: the master element when the device publishes a
    /// software volume there, otherwise every output channel that does. Empty means the device has
    /// no software volume control at all. See the type comment for why master first.
    ///
    /// Without a master element there is no cheap way to ask a device how many channels it has
    /// (`kAudioDevicePropertyStreamConfiguration` returns a variable-length list), so the channels
    /// are probed instead: element `n` up to ``maximumProbedChannels``, keeping the ones that
    /// report a scalar. A device that answers nothing is a device with no software volume.
    private static func volumeElements(
        _ device: AudioObjectID,
        settableOnly: Bool
    ) -> [AudioObjectPropertyElement] {
        let master = kAudioObjectPropertyElementMain
        if hasVolumeProperty(device, element: master),
            !settableOnly || isVolumeSettable(device, element: master)
        {
            return [master]
        }
        return (1...maximumProbedChannels).compactMap { channel in
            let element = AudioObjectPropertyElement(UInt32(channel))
            guard hasVolumeProperty(device, element: element),
                !settableOnly || isVolumeSettable(device, element: element)
            else { return nil }
            return element
        }
    }

    /// The device's volume as it sees it: the master scalar, or the average of the channels for a
    /// device with no master scalar.
    private static func readVolume(_ device: AudioObjectID) -> Float32? {
        let elements = volumeElements(device, settableOnly: false)
        if elements.first == kAudioObjectPropertyElementMain {
            return readVolume(device, element: kAudioObjectPropertyElementMain)
        }
        let values = elements.compactMap { readVolume(device, element: $0) }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Float32(values.count)
    }

    private static func readVolume(
        _ device: AudioObjectID,
        element: AudioObjectPropertyElement
    ) -> Float32? {
        var address = volumeAddress(element: element)
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            return nil
        }
        return value
    }

    private static func writeVolume(
        _ device: AudioObjectID,
        element: AudioObjectPropertyElement,
        value: Float32
    ) -> OSStatus {
        var address = volumeAddress(element: element)
        var value = value
        return AudioObjectSetPropertyData(
            device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
    }
}

#endif
