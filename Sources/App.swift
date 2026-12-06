import AppKit
import ApplicationServices
import OSLog

@main
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.wakamenori.window-tiling", category: "placement")
    private lazy var shortcuts = Shortcuts { [weak self] placement in self?.place(placement) }
    private lazy var settings = Settings { [weak self] in self?.refreshStatus() }
    private var picker: OpenPicker?
    private let thumbnails = Thumbnails()

    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        shortcuts.register()
        if !AXIsProcessTrusted() || shortcuts.hasFailures {
            showSettings()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        refreshStatus()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        picker?.panel.dismiss()
        showSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcuts.unregister()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        picker?.panel.dismiss()
    }

    private func refreshStatus() {
        shortcuts.register()
        settings.refresh(shortcuts: shortcuts.statusText)
    }

    private func showSettings() {
        settings.refresh(shortcuts: shortcuts.statusText)
        settings.show()
    }

    private var displays: [Display] {
        let screens = NSScreen.screens
        guard let desktopTop = screens.first?.frame.maxY else { return [] }
        return screens.map { Display(bounds: $0.frame, workArea: $0.visibleFrame, desktopTop: desktopTop) }
    }

    private func place(_ placement: Placement) {
        let open = picker
        do {
            let window = try (placement == .maximize ? open?.source : nil) ?? ManagedWindow.focused()
            let keepsPicker = open.map { $0.source.isSame(as: window) && $0.side == placement.side?.opposite } ?? false
            if !keepsPicker { open?.panel.dismiss() }
            let original = try window.frame()
            let displays = self.displays
            guard let display = Display.containingMostOf(original, among: displays) ?? displays.first else {
                throw WindowError.noDisplay
            }

            let target = placement.side?.frame(in: display.workArea) ?? display.workArea
            if Settings.logsGeometry {
                logger.notice("App \(window.bundleID, privacy: .public) screen \(String(describing: display.bounds), privacy: .public) work area \(String(describing: display.workArea), privacy: .public) before \(String(describing: original), privacy: .public) requested \(String(describing: target), privacy: .public)")
            }
            let verb = placement == .maximize ? "最大化" : "配置"
            guard try apply(target, to: window, from: original, verb: verb), !keepsPicker,
                  let side = placement.side else { return }
            pickWindow(excluding: window, display: display, side: side.opposite)
        } catch {
            open?.panel.dismiss()
            recordError(error)
        }
    }

    private func pickWindow(excluding tiled: ManagedWindow, display: Display, side: Side) {
        let target = side.frame(in: display.workArea)
        let area = display.appKitFrame(for: target)
        guard area.width >= 265, area.height >= 180 else { return }
        let candidates = WindowCandidate.onScreen(excluding: tiled)
        guard !candidates.isEmpty else { return }
        let panel = WindowPicker(candidates: candidates, area: area, thumbnails: thumbnails) { [weak self] candidate in
            guard let self else { return }
            self.picker = nil
            guard let window = candidate?.window else { return }
            do {
                _ = try self.apply(target, to: window, from: window.frame(), verb: "配置")
                window.raise()
            } catch {
                self.recordError(error)
            }
        }
        picker = OpenPicker(panel: panel, source: tiled, side: side)
        panel.makeKeyAndOrderFront(nil)
    }

    private func apply(_ target: CGRect, to window: ManagedWindow, from original: CGRect, verb: String) throws -> Bool {
        let actual = try window.setFrame(target, from: original)
        if Settings.logsGeometry {
            logger.notice("Applied \(String(describing: actual), privacy: .public)")
        }
        let placed = actual.matchesWindowFrame(target)
        settings.record(placed ? "最後の操作　\(verb)しました。" : "最後の操作　要求した位置・サイズと、適用後の位置・サイズが異なります。")
        return placed
    }

    private func recordError(_ error: Error) {
        let message = switch error {
        case WindowError.accessibilityRequired:
            "アクセシビリティの許可が必要です。"
        case WindowError.noFocusedWindow:
            "操作できる前面ウィンドウがありません。"
        case WindowError.unsupportedWindow:
            "このウィンドウは位置またはサイズを変更できません。"
        case WindowError.noDisplay:
            "ディスプレイ情報を取得できませんでした。"
        default:
            "ウィンドウの位置・サイズを変更できませんでした。"
        }
        settings.record(message)
        if Settings.logsGeometry {
            let detail = if case let WindowError.accessibility(name, code) = error {
                "\(name) AXError \(code.rawValue)"
            } else {
                String(describing: error)
            }
            logger.notice("Placement failed: \(detail, privacy: .public)")
        }
    }
}

private struct OpenPicker {
    let panel: WindowPicker
    let source: ManagedWindow
    let side: Side
}
