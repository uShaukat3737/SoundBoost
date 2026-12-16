import CoreAudio
import Testing
@testable import SoundBoostCore

@Test func classifiesOutputTransports() throws {
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeBuiltIn) == .supported)
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeBluetooth) == .supported)
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeUSB) == .supported)
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeAirPlay) == .airPlay)
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeVirtual) == .unsupported)
    #expect(OutputCompatibility.classify(transport: kAudioDeviceTransportTypeAggregate) == .unsupported)
    #expect(OutputCompatibility.classify(transport: nil) == .supported)
    let id = try #require(OutputDevices.defaultOutputID())
    #expect(OutputCompatibility.transport(of: id) != nil)
}
