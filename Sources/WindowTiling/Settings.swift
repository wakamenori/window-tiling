import AppKit
import ApplicationServices
import OSLog
import ServiceManagement

@MainActor
final class Settings: NSObject {
    private let logger = Logger(subsystem: "com.wakamenori.window-tiling", category: "settings")
    private let accessibilityRow = NSStackView()
    private let screenCaptureRow = NSStackView()
    private let shortcutGrid = NSGridView()
    private let loginItem = NSButton(checkboxWithTitle: "ログイン時に起動", target: nil, action: nil)
    private var window: NSWindow?

    func refresh(shortcuts: [Shortcuts.Row]) {
        accessibilityRow.isHidden = AXIsProcessTrusted()
        screenCaptureRow.isHidden = ScreenCapturePermission.isGranted
        while shortcutGrid.numberOfRows < shortcuts.count {
            let keys = NSTextField(labelWithString: "")
            keys.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            let problem = NSTextField(labelWithString: "")
            problem.textColor = .systemOrange
            shortcutGrid.addRow(with: [keys, NSTextField(labelWithString: ""), problem])
        }
        for (index, row) in shortcuts.enumerated() {
            let cells = (0..<3).map {
                shortcutGrid.cell(atColumnIndex: $0, rowIndex: index).contentView as? NSTextField
            }
            cells[0]?.stringValue = row.keys
            cells[1]?.stringValue = row.action
            cells[2]?.stringValue = row.problem.map { "⚠ \($0)" } ?? ""
        }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        fitWindow()
    }

    func show() {
        if window == nil {
            let accessibilityLabel = NSTextField(labelWithString: "⚠ アクセシビリティの許可が必要です")
            accessibilityLabel.font = .systemFont(ofSize: 13, weight: .semibold)
            accessibilityLabel.textColor = .systemRed
            accessibilityRow.setViews(
                [
                    accessibilityLabel,
                    NSButton(title: "設定を開く", target: self, action: #selector(openAccessibility)),
                ], in: .leading)
            accessibilityRow.spacing = 8

            let screenCaptureLabel = NSTextField(labelWithString: "サムネイルの表示には画面収録の許可が必要です")
            screenCaptureLabel.textColor = .secondaryLabelColor
            screenCaptureRow.setViews(
                [
                    screenCaptureLabel,
                    NSButton(title: "設定を開く", target: self, action: #selector(openScreenCapture)),
                ], in: .leading)
            screenCaptureRow.spacing = 8

            shortcutGrid.columnSpacing = 16
            shortcutGrid.rowSpacing = 6

            loginItem.target = self
            loginItem.action = #selector(toggleLoginItem(_:))

            let quit = NSButton(
                title: "Window Tilingを終了", target: NSApp, action: #selector(NSApplication.terminate(_:)))
            let stack = NSStackView(views: [accessibilityRow, shortcutGrid, screenCaptureRow, loginItem, quit])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 16
            stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
            stack.setCustomSpacing(20, after: loginItem)
            let window = NSWindow(
                contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Window Tiling"
            window.isReleasedWhenClosed = false
            window.contentView = stack
            self.window = window
            fitWindow()
            window.center()
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func fitWindow() {
        guard let window, let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        window.setFrame(frame, display: true)
    }

    @objc private func openAccessibility() {
        if !AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary),
            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func openScreenCapture() {
        ScreenCapturePermission.request()
    }

    @objc private func toggleLoginItem(_ sender: NSButton) {
        let service = SMAppService.mainApp
        do {
            if sender.state == .on {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            logger.error("Login item update failed: \(String(describing: error), privacy: .public)")
        }
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        sender.state = service.status == .enabled ? .on : .off
    }
}

@MainActor
enum ScreenCapturePermission {
    static var isGranted: Bool { CGPreflightScreenCaptureAccess() }

    static func request() {
        if !isGranted, CGRequestScreenCaptureAccess() { return }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
