import AppKit
import ApplicationServices

@MainActor
final class Settings: NSObject {
    private static let diagnosticsKey = "LogMaximizeGeometry"
    private let onRetry: () -> Void
    private let permissionStatus = NSTextField(labelWithString: "")
    private let shortcutStatus = NSTextField(wrappingLabelWithString: "")
    private let screenCaptureStatus = NSTextField(labelWithString: "")
    private let lastResult = NSTextField(wrappingLabelWithString: "")
    private var window: NSWindow?

    static var logsGeometry: Bool {
        UserDefaults.standard.bool(forKey: diagnosticsKey)
    }

    init(onRetry: @escaping () -> Void) {
        self.onRetry = onRetry
    }

    func refresh(shortcuts: String) {
        shortcutStatus.stringValue = shortcuts
        permissionStatus.stringValue = AXIsProcessTrusted()
            ? "アクセシビリティ　許可済み" : "アクセシビリティ　許可が必要です"
        screenCaptureStatus.stringValue = ScreenCapturePermission.isGranted
            ? "サムネイル　許可済み" : "サムネイル　画面収録の許可が必要です"
    }

    func record(_ result: String) {
        lastResult.stringValue = result
    }

    func show() {
        if window == nil {
            let heading = NSTextField(labelWithString: "Window Tiling")
            heading.font = .systemFont(ofSize: 22, weight: .semibold)
            let instructions = NSTextField(wrappingLabelWithString:
                "⌃⌥ Return で最大化。⌃⌥ ← / → で左右に分割し、反対側に置くウィンドウを選べます。")
            let permission = NSButton(title: "アクセシビリティ設定を開く", target: self,
                                      action: #selector(openAccessibility))
            let retry = NSButton(title: "状態を更新", target: self, action: #selector(retryShortcuts))
            let capture = NSButton(title: "画面収録設定を開く", target: self, action: #selector(openScreenCapture))
            let diagnostics = NSButton(checkboxWithTitle: "ウィンドウ配置の座標をログに記録", target: self,
                                       action: #selector(toggleDiagnostics(_:)))
            diagnostics.state = Self.logsGeometry ? .on : .off
            let quit = NSButton(title: "Window Tilingを終了", target: NSApp, action: #selector(NSApplication.terminate(_:)))
            let buttons = NSStackView(views: [permission, retry])
            buttons.spacing = 8
            let stack = NSStackView(views: [heading, instructions, shortcutStatus, permissionStatus, buttons,
                                            screenCaptureStatus, capture, diagnostics, lastResult, quit])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 12
            stack.translatesAutoresizingMaskIntoConstraints = false
            let content = NSView()
            content.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
                stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
                stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            ])
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 470, height: 410),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "設定"
            window.isReleasedWhenClosed = false
            window.contentView = content
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func retryShortcuts() {
        onRetry()
    }

    @objc private func openAccessibility() {
        if !AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func toggleDiagnostics(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: Self.diagnosticsKey)
    }

    @objc private func openScreenCapture() {
        ScreenCapturePermission.request()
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
