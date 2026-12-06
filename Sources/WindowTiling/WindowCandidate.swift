import AppKit
import WindowTilingCore

struct WindowCandidate {
    let window: ManagedWindow
    let id: CGWindowID
    let appName: String
    let title: String

    @MainActor
    static func onScreen(excluding tiled: ManagedWindow) -> [WindowCandidate] {
        let visible =
            (CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements],
                kCGNullWindowID) as? [[String: Any]] ?? [])
            .compactMap(OnScreenWindow.init)
        let byPID = Dictionary(grouping: visible, by: \.pid)
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
        }
        var candidates: [CGWindowID: WindowCandidate] = [:]
        for app in apps {
            guard let appWindows = byPID[app.processIdentifier] else { continue }
            let accessible = ManagedWindow.windows(in: app).compactMap { window -> AccessibleFrame? in
                guard let frame = try? window.frame() else { return nil }
                return AccessibleFrame(window: window, frame: frame, title: window.title)
            }
            for bounds in appWindows {
                let matching = accessible.filter { $0.frame.matchesWindowFrame(bounds.frame) }
                let overlapping = appWindows.filter { $0.frame.matchesWindowFrame(bounds.frame) }
                let match: AccessibleFrame?
                if matching.count == 1 && overlapping.count == 1 {
                    match = matching.first
                } else if let title = bounds.title, !title.isEmpty,
                    overlapping.filter({ $0.title == title }).count == 1
                {
                    let named = matching.filter { $0.title == title }
                    match = named.count == 1 ? named.first : nil
                } else {
                    match = nil
                }
                guard let match, !match.window.isSame(as: tiled) else { continue }
                candidates[bounds.id] = WindowCandidate(
                    window: match.window, id: bounds.id,
                    appName: app.localizedName ?? match.window.bundleID,
                    title: match.title.flatMap { $0.isEmpty ? nil : $0 } ?? "タイトルなし"
                )
            }
        }
        return visible.compactMap { candidates[$0.id] }
    }
}

private struct AccessibleFrame {
    let window: ManagedWindow
    let frame: CGRect
    let title: String?
}

private struct OnScreenWindow {
    let id: CGWindowID
    let pid: pid_t
    let frame: CGRect
    let title: String?

    init?(_ info: [String: Any]) {
        guard info[kCGWindowLayer as String] as? Int == 0,
            let id = info[kCGWindowNumber as String] as? CGWindowID,
            let pid = info[kCGWindowOwnerPID as String] as? pid_t,
            let bounds = info[kCGWindowBounds as String] as? NSDictionary,
            let frame = CGRect(dictionaryRepresentation: bounds)
        else { return nil }
        self.id = id
        self.pid = pid
        self.frame = frame
        title = info[kCGWindowName as String] as? String
    }
}
