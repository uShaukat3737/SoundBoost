import AppKit
import Observation
import SwiftUI

/// The menu bar icon and its popover. Unlike `MenuBarExtra`, it can be opened from code (the hotkey).
@MainActor
final class StatusItemController {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()

    init(model: AppModel) {
        self.model = model
        let host = NSHostingController(rootView: MainPanel(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        item.button?.target = self
        item.button?.action = #selector(toggle)
        trackIcon()
    }

    func show() {
        guard let button = item.button, !popover.isShown else { return }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func toggle() {
        popover.isShown ? popover.performClose(nil) : show()
    }

    /// Keeps the icon in step with the on/off switch.
    private func trackIcon() {
        let enabled = withObservationTracking { model.settings.enabled } onChange: { [weak self] in
            Task { @MainActor in self?.trackIcon() }
        }
        let name = enabled ? "speaker.wave.3.fill" : "speaker.slash"
        item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "SoundBoost")
    }
}
