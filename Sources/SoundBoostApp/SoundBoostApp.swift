import AppKit
import SwiftUI

@main
struct SoundBoostApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // The UI lives in the status item's popover; SwiftUI needs at least one scene.
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppModel()
        let statusItem = StatusItemController(model: model)
        model.showWindow = { [weak statusItem] in statusItem?.show() }
        self.model = model
        self.statusItem = statusItem
    }
}
