import Foundation
import Testing
@testable import SoundBoostCore

@Test func addingRejectsBadNamesAndImportRejectsJunk() {
    #expect(throws: PresetLibrary.Error.emptyName) { try PresetLibrary.adding(name: "  ", gains: [], to: []) }
    #expect(throws: PresetLibrary.Error.builtInName) { try PresetLibrary.adding(name: "bass boost", gains: [], to: []) }
    let full = (0..<CustomPreset.maxCount).map { CustomPreset(name: "p\($0)", gains: []) }
    #expect(throws: PresetLibrary.Error.full) { try PresetLibrary.adding(name: "one more", gains: [], to: full) }

    #expect(throws: PresetLibrary.Error.unreadable) { try PresetLibrary.importPresets(Data("nope".utf8)) }
    #expect(throws: PresetLibrary.Error.unreadable) { try PresetLibrary.importPresets(Data(#"{"format":"other","version":1,"presets":[]}"#.utf8)) }
    #expect(throws: PresetLibrary.Error.tooLarge) { try PresetLibrary.importPresets(Data(count: PresetLibrary.maxImportBytes + 1)) }
}

@Test func presetsRoundTripAndMergeReplacesSameName() throws {
    var presets = try PresetLibrary.adding(name: " Late night ", gains: [3, 2, 1], to: [])
    presets = try PresetLibrary.adding(name: "Car", gains: [5], to: presets)
    presets = try PresetLibrary.adding(name: "late NIGHT", gains: [1], to: presets)
    #expect(presets.map(\.name) == ["Car", "late NIGHT"])

    let imported = try PresetLibrary.importPresets(try PresetLibrary.export(presets))
    #expect(imported == presets)

    let merged = PresetLibrary.merging([CustomPreset(name: "car", gains: [9])], into: presets)
    #expect(merged.map(\.name) == ["late NIGHT", "car"])
    #expect(merged[1].gains[0] == 9)
    #expect(PresetLibrary.removing("CAR", from: merged).map(\.name) == ["late NIGHT"])
}
