import AppKit
import SwiftUI

private struct DetachedWindowKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside the detached window, which scrolls the whole panel itself.
    var isDetachedWindow: Bool {
        get { self[DetachedWindowKey.self] }
        set { self[DetachedWindowKey.self] = newValue }
    }
}

/// The panel as it appears in its own window: one scroll view over the whole panel,
/// on the popover's translucent background, keeping its blue "on" colours while another app is in front.
struct DetachedPanel: View {
    let model: AppModel

    var body: some View {
        ScrollView { MainPanel(model: model) }
            .background(FrostedBackground().ignoresSafeArea())
            .environment(\.isDetachedWindow, true)
            .environment(\.controlActiveState, .key)
    }
}

/// The popover material, blended with what's behind the window and kept while the window is inactive.
struct FrostedBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
