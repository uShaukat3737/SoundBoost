import AppKit
import Observation
import SoundBoostCore
import SwiftUI

/// The menu bar icon and its popover. Unlike `MenuBarExtra`, it can be opened from code (the hotkey).
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    static let detachedMinHeight: CGFloat = 300
    /// The panel as a standalone window, once dragged off the menu bar.
    private var detachedWindow: NSPanel?
    /// Keeps the window's SwiftUI controller alive; the window only holds its view.
    private var detachedHost: NSViewController?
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
        super.init()
        let host = NSHostingController(rootView: MainPanel(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.delegate = self
        item.button?.target = self
        item.button?.action = #selector(toggle)
        trackIcon()
        NotificationCenter.default.addObserver(forName: NSPopover.didCloseNotification, object: popover,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.anchorWindow.orderOut(nil)
                self?.focusDetachedWindow()
            }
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

    /// Dragging the panel away turns it into a floating window (HIG: let people detach a popover).
    func popoverShouldDetach(_ popover: NSPopover) -> Bool { true }

    /// A real, height-resizable window with standard buttons, instead of the popover's own detached look.
    func detachableWindow(for popover: NSPopover) -> NSWindow? {
        detachedWindow?.close()
        let host = NSHostingController(rootView: DetachedPanel(model: model))
        host.sizingOptions = []
        let window = NSPanel(contentRect: .zero,
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: true)
        window.contentViewController = host
        detachedHost = host
        window.isOpaque = false
        window.backgroundColor = .clear
        window.title = "SoundBoost"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        // A normal window: other apps can cover it.
        window.isFloatingPanel = false
        window.level = .normal
        window.hidesOnDeactivate = false
        window.standardWindowButton(.zoomButton)?.isHidden = true
        // Minimise goes back to the menu bar icon, not the Dock (SoundBoost has no Dock icon).
        window.standardWindowButton(.miniaturizeButton)?.target = self
        window.standardWindowButton(.miniaturizeButton)?.action = #selector(minimizeToMenuBar)
        window.isReleasedWhenClosed = false
        // Stays on the desktop it was detached on, like any window.
        window.collectionBehavior = [.managed]
        // Fixed width (the layout is built for it); the height is the user's. The popover animates into
        // this frame, so it starts at the popover's size plus the title bar.
        window.setContentSize(popover.contentSize)
        let titleBar = window.frame.height - window.contentLayoutRect.height
        window.contentMinSize = NSSize(width: MainPanel.width, height: Self.detachedMinHeight)
        window.contentMaxSize = NSSize(width: MainPanel.width, height: .greatestFiniteMagnitude)
        window.setContentSize(NSSize(width: MainPanel.width, height: popover.contentSize.height + titleBar))
        detachedWindow = window
        return window
    }

    /// After a detach the popover closes and takes focus with it; hand focus to the new window,
    /// otherwise it draws its "on" colours grey until it's clicked.
    private func focusDetachedWindow() {
        guard let window = detachedWindow, window.isVisible else { return }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func minimizeToMenuBar() {
        detachedWindow?.close()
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
