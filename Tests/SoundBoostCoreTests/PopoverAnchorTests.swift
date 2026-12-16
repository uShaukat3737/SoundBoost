import CoreGraphics
import Testing
@testable import SoundBoostCore

@Test func anchorKeepsTheIconsDistanceFromTheRightEdgeOnTheTargetScreen() {
    let main = CGRect(x: 0, y: 0, width: 1_512, height: 982)
    let external = CGRect(x: 1_512, y: 0, width: 2_560, height: 1_440)
    let icon = CGRect(x: 1_200, y: 958, width: 24, height: 24)        // 288 pt from main's right edge
    // Same screen: where the icon is, just under the top.
    #expect(PopoverAnchor.rect(icon: icon, iconScreen: main, target: main, menuBarHeight: 24)
            == CGRect(x: 1_200, y: 958, width: 24, height: 24))
    // Another screen: same distance from its right edge, at its top.
    #expect(PopoverAnchor.rect(icon: icon, iconScreen: main, target: external, menuBarHeight: 24)
            == CGRect(x: 1_512 + 2_560 - 312, y: 1_416, width: 24, height: 24))
    // Icon nowhere sensible (off its screen): kept inside the target screen.
    let lost = CGRect(x: -5_000, y: -5_000, width: 24, height: 24)
    let r = PopoverAnchor.rect(icon: lost, iconScreen: main, target: main, menuBarHeight: 24)
    #expect(main.contains(r))
}
