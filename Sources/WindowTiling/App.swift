import AppKit
import ApplicationServices
import Carbon
import OSLog
import WindowTilingCore

@main
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.wakamenori.window-tiling", category: "placement")
    private lazy var shortcuts = Shortcuts { [weak self] placement, code in
        if code == kVK_ANSI_K, let panel = self?.picker?.panel {
            panel.moveSelection(by: -1)
        } else {
            self?.place(placement)
        }
    }
    private let settings = Settings()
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
        settings.refresh(shortcuts: shortcuts.rows)
    }

    private func showSettings() {
        settings.refresh(shortcuts: shortcuts.rows)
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
            logger.notice(
                "App \(window.bundleID, privacy: .public) screen \(String(describing: display.bounds), privacy: .public) work area \(String(describing: display.workArea), privacy: .public) before \(String(describing: original), privacy: .public) requested \(String(describing: target), privacy: .public)"
            )
            guard try apply(target, to: window, from: original), !keepsPicker,
                let side = placement.side
            else { return }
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
                _ = try self.apply(target, to: window, from: window.frame())
                window.raise()
            } catch {
                self.recordError(error)
            }
        }
        picker = OpenPicker(panel: panel, source: tiled, side: side)
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
    }

    private func apply(_ target: CGRect, to window: ManagedWindow, from original: CGRect) throws -> Bool {
        let actual = try window.setFrame(target, from: original)
        let placed = actual.matchesWindowFrame(target)
        logger.notice("Applied \(String(describing: actual), privacy: .public) matches \(placed, privacy: .public)")
        return placed
    }

    private func recordError(_ error: Error) {
        let detail =
            if case WindowError.accessibility(let name, let code) = error {
                "\(name) AXError \(code.rawValue)"
            } else {
                String(describing: error)
            }
        logger.error("Placement failed: \(detail, privacy: .public)")
    }
}

private struct OpenPicker {
    let panel: WindowPicker
    let source: ManagedWindow
    let side: Side
}
