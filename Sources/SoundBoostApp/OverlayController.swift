import AppKit
import SwiftUI

/// The on-screen HUD shown when a hotkey changes something, plus the optional feedback sound.
@MainActor
final class OverlayController {
    static let size = NSSize(width: 220, height: 170)
    static let bottomOffset: CGFloat = 140
    static let visibleSeconds: Double = 1.2
    static let feedbackSound = "Tink"

    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func show(icon: String, title: String, level: Double?) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = NSHostingView(rootView: OverlayView(icon: icon, title: title, level: level))
        position(panel)
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideTask?.cancel()
        hideTask = Task { [weak panel] in
            try? await Task.sleep(for: .seconds(Self.visibleSeconds))
            guard !Task.isCancelled else { return }
            panel?.orderOut(nil)
        }
    }

    func playFeedback() {
        NSSound(named: Self.feedbackSound)?.play()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: Self.size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        return panel
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: screen.midX - Self.size.width / 2, y: screen.minY + Self.bottomOffset))
    }
}

private struct OverlayView: View {
    let icon: String
    let title: String
    let level: Double?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 52))
            Text(title).font(.headline).lineLimit(1)
            if let level {
                ProgressView(value: level).progressViewStyle(.linear)
            }
        }
        .padding(20)
        .frame(width: OverlayController.size.width, height: OverlayController.size.height)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
    }
}
