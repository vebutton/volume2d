// C2 — System volume connection tests.
//
// One test per test case in the C2 item, with that item's stated inputs and expected values,
// then one test per acceptance criterion. Every test drives the connection through a fake
// device: system audio sits behind the ``SystemVolumeDevice`` protocol precisely so that no
// test needs real hardware (acceptance criterion 4).
//
// The item's fifth test case — "Operator: try two real output devices" — is a hand check and
// is not automated here. The macOS CoreAudio device is what that check exercises; the
// connection itself is fully covered by these fakes.

import Foundation
import Testing

@testable import VolumePad

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

/// A stand-in output device: the volume is a plain stored number and every write is recorded,
/// so a test can assert exactly what was and was not applied to the system.
private final class FakeVolumeDevice: SystemVolumeDevice {

    /// What the device reports when read.
    var volume: Double

    /// What the device reports about itself.
    var capability: SystemVolumeCapability

    /// The name the pad puts in its message.
    var name: String?

    /// Set to make every write fail with this error, the way a device that changed under us
    /// would.
    var writeError: SystemVolumeError?

    /// Every volume written through ``setVolume(_:)``, in order.
    private(set) var writes: [Double] = []

    /// Every error thrown out of ``setVolume(_:)``, in order.
    private(set) var thrownErrors: [SystemVolumeError] = []

    /// Observation starts minus stops: 0 while closed, 1 while open.
    private(set) var observerBalance = 0

    private var onChange: (() -> Void)?

    init(
        volume: Double = 0,
        capability: SystemVolumeCapability = .software,
        name: String? = "Fake Output"
    ) {
        self.volume = volume
        self.capability = capability
        self.name = name
    }

    // MARK: SystemVolumeDevice

    func setVolume(_ volume: Double) throws {
        if let error = writeError {
            thrownErrors.append(error)
            throw error
        }
        guard capability == .software else { throw SystemVolumeError.noVolumeControl }
        writes.append(volume)
        self.volume = volume
    }

    func startObservingVolumeChanges(_ onChange: @escaping () -> Void) {
        self.onChange = onChange
        observerBalance += 1
    }

    func stopObservingVolumeChanges() {
        onChange = nil
        observerBalance -= 1
    }

    /// The media keys or Control Center moving the volume. Only reaches the pad while it is
    /// open, because that is the only time the connection is observing.
    func changeExternally(to newVolume: Double) {
        volume = newVolume
        onChange?()
    }
}

/// The bare minimum a conformer needs: ``SystemVolumeDevice/name`` and the two observation
/// methods have defaults, so a device that implements nothing else still drives a connection.
private final class MinimalFakeDevice: SystemVolumeDevice {
    var volume: Double
    var capability: SystemVolumeCapability = .software
    private(set) var writes: [Double] = []

    init(volume: Double) { self.volume = volume }

    func setVolume(_ volume: Double) throws {
        writes.append(volume)
        self.volume = volume
    }
}

/// Collects what a connection reports so a test can assert the whole sequence at once.
private final class Recorder {
    var volumes: [Double] = []
    var sensitivities: [Double] = []
    var statuses: [SystemVolumeStatus] = []
    var errors: [any Error] = []
}

@Suite("SystemVolumeConnection — C2 system volume connection")
struct SystemVolumeConnectionTests {

    // MARK: - Test cases from the item

    /// Test case "With a fake device at 0.3, opening the pad shows 0.3."
    @Test("Fake device at 0.3: opening the pad shows 0.3")
    func openingShowsTheDeviceVolumeOf03() {
        let device = FakeVolumeDevice(volume: 0.3)
        let connection = SystemVolumeConnection(device: device)

        let status = connection.open()

        #expect(connection.isOpen)
        #expect(status == .connected(volume: 0.3))
        #expect(connection.status == .connected(volume: 0.3))
        #expect(isClose(connection.control.volume, 0.3)) // the pad's own reading of the level
        #expect(status.message == nil)                   // nothing to tell the user
        #expect(device.writes.isEmpty)                   // opening reads, it does not write
    }

    /// Test case "The control reports 0.6: the fake device is set to 0.6."
    @Test("Control reports 0.6: the fake device is set to 0.6")
    func volumeReportedByTheControlIsAppliedToTheDevice() {
        let device = FakeVolumeDevice(volume: 0.3)
        let connection = SystemVolumeConnection(device: device)
        connection.open()
        let rec = Recorder()
        connection.onVolumeChange = { rec.volumes.append($0) }

        // Exactly what the control does after a vertical movement.
        connection.control.onVolumeChange?(0.6)

        #expect(device.writes == [0.6])
        #expect(isClose(device.volume, 0.6))
        #expect(connection.status == .connected(volume: 0.6))
        #expect(rec.volumes == [0.6])
    }

    /// Test case "The fake device changes to 0.8 while the pad is closed: reopening shows 0.8."
    @Test("Fake device changes to 0.8 while closed: reopening shows 0.8")
    func reopeningReReadsTheDeviceVolume() {
        let device = FakeVolumeDevice(volume: 0.3)
        let connection = SystemVolumeConnection(device: device)
        connection.open()
        connection.close()

        #expect(!connection.isOpen)
        #expect(device.observerBalance == 0) // closed means no longer watching

        device.changeExternally(to: 0.8) // media keys, while the pad is shut
        #expect(isClose(connection.control.volume, 0.3)) // nothing noticed, nothing changed

        let status = connection.open()

        #expect(status == .connected(volume: 0.8))
        #expect(isClose(connection.control.volume, 0.8))
        #expect(device.writes.isEmpty) // the new reading is read, not written back
    }

    /// Test case "A fake device with no volume control: the message shows and nothing is set."
    @Test("Fake device with no volume control: the message shows and nothing is set")
    func deviceWithoutVolumeControlShowsAMessageAndIsNeverSet() {
        let device = FakeVolumeDevice(capability: .noSoftwareControl, name: "Studio Display")
        let connection = SystemVolumeConnection(device: device)
        let rec = Recorder()
        connection.onStatusChange = { rec.statuses.append($0) }

        let status = connection.open()

        #expect(status == .noVolumeControl(deviceName: "Studio Display"))
        #expect(connection.status?.message != nil)

        // The message is something the pad can put on screen: it names the device and says
        // what to do instead, so the failure is never silent (criterion 3).
        let message = status.message ?? ""
        #expect(message.contains("Studio Display"))
        #expect(message.contains("no software volume control"))

        // Nothing is set: neither by opening, nor by moving the pad afterwards.
        connection.handle(MovementEvent(dx: 0, dy: 0.2))
        connection.control.onVolumeChange?(0.9)
        #expect(device.writes.isEmpty)
        #expect(rec.statuses == [.noVolumeControl(deviceName: "Studio Display")])
    }

    // MARK: - Acceptance criteria

    /// Criterion 1: a volume reported by the control is applied to the output device — here
    /// driven end to end through a movement event rather than a direct callback.
    @Test("Criterion 1: moving the pad changes the device's volume")
    func movingThePadChangesTheDeviceVolume() {
        let device = FakeVolumeDevice(volume: 0.5)
        let connection = SystemVolumeConnection(device: device, sensitivityPosition: 1.0)
        connection.open()

        connection.handle(MovementEvent(dx: 0, dy: 0.1)) // right edge: gain 1.0

        #expect(device.writes == [0.6])
        #expect(isClose(connection.control.volume, 0.6))
        #expect(connection.status == .connected(volume: 0.6))
    }

    /// Criterion 2: a change made elsewhere shows on the pad while it is open, without the
    /// connection writing the value straight back to the device.
    @Test("Criterion 2: a change made elsewhere shows while the pad is open")
    func externalChangeWhileOpenShowsOnThePad() {
        let device = FakeVolumeDevice(volume: 0.4)
        let connection = SystemVolumeConnection(device: device)
        connection.open()
        let rec = Recorder()
        connection.onVolumeChange = { rec.volumes.append($0) }

        device.changeExternally(to: 0.7) // a media key

        #expect(connection.status == .connected(volume: 0.7))
        #expect(isClose(connection.control.volume, 0.7)) // the pad is ready for the next nudge
        #expect(rec.volumes == [0.7])
        #expect(device.writes.isEmpty)
    }

    /// Criterion 3: a device that refuses the write ends up showing the message too, so a
    /// device that disagrees with what it claimed is still not a silent failure.
    @Test("Criterion 3: a refused write shows the message")
    func refusedWriteShowsTheMessage() {
        let device = FakeVolumeDevice(volume: 0.5)
        device.writeError = .noVolumeControl
        let connection = SystemVolumeConnection(device: device)
        connection.open()
        let rec = Recorder()
        connection.onStatusChange = { rec.statuses.append($0) }
        connection.onError = { rec.errors.append($0) }

        connection.handle(MovementEvent(dx: 0, dy: 0.1))

        #expect(rec.errors.count == 1)
        #expect(connection.status == .noVolumeControl(deviceName: "Fake Output"))
        #expect(connection.status?.message != nil)
        #expect(rec.statuses == [.noVolumeControl(deviceName: "Fake Output")])
    }

    /// Some other refusal (the device went away mid-drag, the audio server said no) is reported
    /// to the caller without claiming the device has no volume control.
    @Test("A write the audio system refuses is reported, not turned into the wrong message")
    func otherWriteErrorIsReportedOnly() {
        let device = FakeVolumeDevice(volume: 0.5)
        device.writeError = .systemFailure(code: -1)
        let connection = SystemVolumeConnection(device: device)
        connection.open()
        let rec = Recorder()
        connection.onStatusChange = { rec.statuses.append($0) }
        connection.onError = { rec.errors.append($0) }

        connection.handle(MovementEvent(dx: 0, dy: 0.1))

        #expect(rec.errors.count == 1)
        #expect(connection.status == .connected(volume: 0.5)) // unchanged: the device may be fine
        #expect(rec.statuses.isEmpty)
    }

    /// Criterion 4: the connection is built against the protocol alone. A conformer that only
    /// implements the required members — no name, no change observation — still works.
    @Test("Criterion 4: a minimal fake device is enough to drive the connection")
    func minimalFakeDeviceDrivesTheConnection() {
        let device = MinimalFakeDevice(volume: 0.25)
        let connection = SystemVolumeConnection(device: device, sensitivityPosition: 1.0)

        #expect(connection.open() == .connected(volume: 0.25))
        connection.handle(MovementEvent(dx: 0, dy: 0.1))
        #expect(device.writes == [0.35])
        #expect(isClose(connection.control.volume, 0.35))

        connection.close()
        #expect(!connection.isOpen)
    }

    // MARK: - Behaviour the connection adds around the criteria

    /// Reopening re-reads the volume but keeps the sensitivity the user last set, so tuning is
    /// not lost by dismissing and reopening the popover. (Whether sensitivity persists across
    /// launches is still open — TODO.md §3 — this is only within one run.)
    @Test("Reopening keeps the sensitivity and re-reads the volume")
    func reopeningKeepsSensitivity() {
        let device = FakeVolumeDevice(volume: 0.5)
        let connection = SystemVolumeConnection(device: device, sensitivityPosition: 0.5)
        connection.open()
        let rec = Recorder()
        connection.onSensitivityChange = { rec.sensitivities.append($0) }

        connection.handle(MovementEvent(dx: 0.3, dy: 0))
        #expect(isClose(connection.control.sensitivityPosition, 0.8))
        #expect(rec.sensitivities == [0.8])

        device.changeExternally(to: 0.2)
        connection.close()
        let status = connection.open()

        #expect(status == .connected(volume: 0.2))
        #expect(isClose(connection.control.volume, 0.2))
        #expect(isClose(connection.control.sensitivityPosition, 0.8)) // carried over
    }

    /// Events fed in while the pad is closed move the pad but never touch the device.
    @Test("Nothing is set while the pad is closed")
    func nothingIsSetWhileClosed() {
        let device = FakeVolumeDevice(volume: 0.5)
        let connection = SystemVolumeConnection(device: device, sensitivityPosition: 1.0)

        connection.handle(MovementEvent(dx: 0, dy: 0.1)) // never opened
        #expect(device.writes.isEmpty)

        connection.open()
        connection.close()
        connection.handle(MovementEvent(dx: 0, dy: 0.1))
        #expect(device.writes.isEmpty)
    }

    /// A machine with no default output device gets its own message rather than a pad that
    /// pretends to work.
    @Test("No output device says so")
    func noOutputDeviceShowsAMessage() {
        let device = FakeVolumeDevice(capability: .noOutputDevice, name: nil)
        let connection = SystemVolumeConnection(device: device)

        let status = connection.open()

        #expect(status == .noOutputDevice)
        #expect(status.message?.contains("no output device") == true)
        #expect(device.writes.isEmpty)
    }
}
