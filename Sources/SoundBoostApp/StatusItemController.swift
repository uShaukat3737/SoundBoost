import AppKit
import Observation
import SoundBoostCore
import SwiftUI

/// The menu bar icon and its popover. Unlike `MenuBarExtra`, it can be opened from code (the hotkey).
@MainActor
final class StatusItemController {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let anchorWindow: NSWindow = {
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return window
    }()

    init(model: AppModel) {
        self.model = model
        let host = NSHostingController(rootView: MainPanel(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        item.button?.target = self
        item.button?.action = #selector(toggle)
        trackIcon()
        NotificationCenter.default.addObserver(forName: NSPopover.didCloseNotification, object: popover,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.anchorWindow.orderOut(nil) }
        }
    }

    func show() {
        guard let button = item.button, !popover.isShown else { return }
        NSApp.activate()
        let anchor = fallbackAnchor(for: button) ?? button
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// The icon can't anchor the popover when the menu bar is hidden (a full-screen app) or on another
    /// screen; then the popover opens from an invisible stand-in at the icon's usual spot.
    private func fallbackAnchor(for button: NSStatusBarButton) -> NSView? {
        guard let iconWindow = button.window, let iconScreen = iconWindow.screen,
              let target = NSScreen.main else { return nil }
        let iconShowing = iconWindow.occlusionState.contains(.visible) && iconScreen == target
        guard !iconShowing else { return nil }
        let rect = PopoverAnchor.rect(icon: iconWindow.frame, iconScreen: iconScreen.frame,
                                      target: target.frame, menuBarHeight: NSStatusBar.system.thickness)
        anchorWindow.setFrame(rect, display: false)
        anchorWindow.orderFrontRegardless()
        return anchorWindow.contentView
    }

    @objc private func toggle() {
        popover.isShown ? popover.performClose(nil) : show()
    }

    /// Keeps the icon in step with the on/off switch.
    private func trackIcon() {
        let enabled = withObservationTracking { model.settings.enabled } onChange: { [weak self] in
            Task { @MainActor in self?.trackIcon() }
        }
        item.button?.image = MenuBarIcon.image(enabled: enabled)
    }
}
