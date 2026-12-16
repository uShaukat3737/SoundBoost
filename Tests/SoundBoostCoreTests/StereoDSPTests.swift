import Testing
@testable import SoundBoostCore

/// Runs `body` on copies of two channel arrays and returns the processed copies.
func process(_ l: [Float], _ r: [Float], _ body: (UnsafeMutablePointer<Float>, UnsafeMutablePointer<Float>, Int) -> Void) -> ([Float], [Float]) {
    guard !l.isEmpty else { return (l, r) }
    var l = l, r = r
    l.withUnsafeMutableBufferPointer { lp in
        r.withUnsafeMutableBufferPointer { rp in body(lp.baseAddress!, rp.baseAddress!, lp.count) }
    }
    return (l, r)
}

@Test func widthZeroIsMonoWidthOneIsUnchanged() {
    let (ml, mr) = process([1, 0.5], [0, -0.5]) { StereoDSP.applyWidth(0, left: $0, right: $1, frames: $2) }
    #expect(ml == [0.5, 0] && mr == [0.5, 0])

    let (il, ir) = process([1, 0.5], [0, -0.5]) { StereoDSP.applyWidth(1, left: $0, right: $1, frames: $2) }
    #expect(il == [1, 0.5] && ir == [0, -0.5])

    let (zl, zr) = process([], []) { StereoDSP.applyWidth(2, left: $0, right: $1, frames: $2) }
    #expect(zl.isEmpty && zr.isEmpty)
}

@Test func balanceCentreIsUnchangedAndExtremesSilenceOneSide() {
    let (cl, cr) = process([1, 1], [1, 1]) { StereoDSP.applyBalance(0, left: $0, right: $1, frames: $2) }
    #expect(cl == [1, 1] && cr == [1, 1])

    let (ll, lr) = process([1, 1], [1, 1]) { StereoDSP.applyBalance(-1, left: $0, right: $1, frames: $2) }
    #expect(ll == [1, 1] && lr == [0, 0])

    let (hl, hr) = process([1], [1]) { StereoDSP.applyBalance(0.5, left: $0, right: $1, frames: $2) }
    #expect(hl == [0.5] && hr == [1])
}

@Test func gainConvertsDecibelsAndZeroIsUnchanged() {
    #expect(StereoDSP.linearGain(db: 0) == 1)
    #expect(abs(StereoDSP.linearGain(db: 6) - 1.9953) < 0.001)
    #expect(abs(StereoDSP.linearGain(db: -20) - 0.1) < 0.0001)

    let (l, r) = process([0.5], [-0.25]) { StereoDSP.applyGain(2, left: $0, right: $1, frames: $2) }
    #expect(l == [1] && r == [-0.5])
}

@Test func phaseInvertFlipsOnlyTheRightChannel() {
    let (l, r) = process([0.5, -0.25], [0.5, -0.25]) { StereoDSP.invertRight(left: $0, right: $1, frames: $2) }
    #expect(l == [0.5, -0.25] && r == [-0.5, 0.25])
}
