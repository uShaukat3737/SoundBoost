import Testing
@testable import SoundBoostCore

@Test func listsOutputDevicesIncludingTheDefault() throws {
    let devices = OutputDevices.all()
    #expect(!devices.isEmpty)
    #expect(Set(devices.map(\.uid)).count == devices.count)
    #expect(devices.allSatisfy { !$0.name.isEmpty && !$0.uid.isEmpty })
    let defaultUID = try #require(OutputDevices.defaultOutputUID())
    #expect(devices.contains { $0.uid == defaultUID })
    #expect(OutputDevices.deviceID(forUID: "no-such-device") == nil)
    #expect(OutputDevices.deviceID(forUID: defaultUID) != nil)
}
