import CoreGraphics

/// Where to open the menu bar popover when the icon itself can't be used (menu bar hidden by a
/// full-screen app, or the icon on another screen): the icon's usual spot on `target`, the same
/// distance from the right edge, just under the top.
public enum PopoverAnchor {
    public static func rect(icon: CGRect, iconScreen: CGRect, target: CGRect, menuBarHeight: CGFloat) -> CGRect {
        let fromRight = iconScreen.maxX - icon.maxX
        let x = min(max(target.maxX - fromRight - icon.width, target.minX), target.maxX - icon.width)
        return CGRect(x: x, y: target.maxY - menuBarHeight, width: icon.width, height: menuBarHeight)
    }
}
