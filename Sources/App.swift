import AppKit
import ApplicationServices
import OSLog

@main
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.wakamenori.window-tiling", category: "maximize")
    private lazy var shortcuts = Shortcuts { [weak self] placement in self?.place(placement) }
    private lazy var settings = Settings { [weak self] in self?.refreshStatus() }
    private var picker: WindowPicker?
    private var pendingReadback: DispatchWorkItem?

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
        picker?.dismiss()
        showSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcuts.unregister()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        picker?.dismiss()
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
        picker?.dismiss()
        pendingReadback?.cancel()
        pendingReadback = nil
        do {
            let window = try ManagedWindow.focused()
            let original = try window.frame()
            let displays = self.displays
            guard let display = Display.containingMostOf(original, among: displays) ?? displays.first else {
                throw WindowError.noDisplay
            }

            let target = placement.side?.frame(in: display.workArea) ?? display.workArea
            if Settings.logsGeometry {
                logger.notice("App \(window.bundleID, privacy: .public) screen \(String(describing: display.bounds), privacy: .public) work area \(String(describing: display.workArea), privacy: .public) before \(String(describing: original), privacy: .public) requested \(String(describing: target), privacy: .public)")
            }
            if !original.matchesWindowFrame(target) { try window.setFrame(target) }
            readBack(window, target: target, verb: placement == .maximize ? "最大化" : "配置") { [weak self] in
                guard let side = placement.side else { return }
                self?.pickWindow(excluding: window, display: display, side: side.opposite)
            }
        } catch {
            recordError(error)
        }
    }

    private func pickWindow(excluding tiled: ManagedWindow, display: Display, side: Side) {
        // Leave the shortcut's original window in control if focus changed during the readback.
        guard let focused = try? ManagedWindow.focused(), focused.isSame(as: tiled),
              displays.contains(display) else { return }
        let target = side.frame(in: display.workArea)
        let area = display.appKitFrame(for: target)
        guard area.width >= 265, area.height >= 180 else { return }
        let candidates = WindowCandidate.onScreen(excluding: tiled)
        guard !candidates.isEmpty else { return }
        let panel = WindowPicker(candidates: candidates, area: area) { [weak self] candidate in
            guard let self else { return }
            self.picker = nil
            guard let candidate,
                  self.displays.contains(display) else { return }
            do {
                try candidate.window.setFrame(target)
                candidate.window.raise()
                self.readBack(candidate.window, target: target, verb: "配置")
            } catch {
                self.recordError(error)
            }
        }
        picker = panel
        panel.makeKeyAndOrderFront(nil)
    }

    private func readBack(_ window: ManagedWindow, target: CGRect, verb: String, onPlaced: (() -> Void)? = nil) {
        if let actual = try? window.frame(), actual.matchesWindowFrame(target) {
            finishPlacement(actual, target: target, verb: verb, onPlaced: onPlaced)
            return
        }
        // Some apps report the old frame briefly while resizing.
        let readback = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingReadback = nil
            do {
                self.finishPlacement(try window.frame(), target: target, verb: verb, onPlaced: onPlaced)
            } catch {
                self.recordError(error)
            }
        }
        pendingReadback = readback
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(150), execute: readback)
    }

    private func finishPlacement(_ actual: CGRect, target: CGRect, verb: String, onPlaced: (() -> Void)?) {
        if Settings.logsGeometry {
            logger.notice("Applied \(String(describing: actual), privacy: .public)")
        }
        if actual.matchesWindowFrame(target) {
            settings.record("最後の操作　\(verb)しました。")
            onPlaced?()
        } else {
            settings.record("最後の操作　要求した位置・サイズと、適用後の位置・サイズが異なります。")
        }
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
            logger.notice("Maximize failed: \(String(describing: error), privacy: .public)")
        }
    }
}
