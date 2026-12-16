import AppKit
import ServiceManagement
import UniformTypeIdentifiers

/// Open/save panels. The app is a menu bar agent, so it must activate first or the panel opens behind other windows.
@MainActor
enum SystemPanels {
    static func openFiles(types: [UTType], multiple: Bool, prompt: String) -> [URL] {
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = multiple
        panel.canChooseDirectories = false
        panel.prompt = prompt
        return panel.runModal() == .OK ? panel.urls : []
    }

    static func saveFile(name: String, type: UTType) -> URL? {
        NSApp.activate()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = name
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func confirm(_ title: String, detail: String, action: String) -> Bool {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.alertStyle = .warning
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: String(localized: "Cancel"))
        return alert.runModal() == .alertFirstButtonReturn
    }
}

/// Start at login, via the system's login item service.
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) throws {
        enabled ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister()
    }
}
