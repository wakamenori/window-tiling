import AppKit
import ScreenCaptureKit

@MainActor
final class Thumbnails {
    private(set) var images: [CGWindowID: NSImage] = [:]
    private var generation = 0

    func refresh(_ ids: [CGWindowID], onUpdate: @escaping (CGWindowID) -> Void) {
        generation += 1
        let current = generation
        images = images.filter { ids.contains($0.key) }
        Task { [weak self] in
            guard
                let content = try? await SCShareableContent.excludingDesktopWindows(
                    true, onScreenWindowsOnly: true
                ), self?.generation == current
            else { return }
            for window in content.windows where ids.contains(window.windowID) {
                Task { [weak self] in
                    guard let image = await Self.capture(window), let self, self.generation == current else { return }
                    self.images[window.windowID] = NSImage(cgImage: image, size: .zero)
                    onUpdate(window.windowID)
                }
            }
        }
    }

    func cancel() {
        generation += 1
    }

    private static func capture(_ window: SCWindow) async -> CGImage? {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let frame = filter.contentRect
        guard frame.width > 0, frame.height > 0 else { return nil }
        let scale = min(300 / frame.width, 188 / frame.height, 1)
        let config = SCStreamConfiguration()
        config.width = max(1, Int((frame.width * scale).rounded()))
        config.height = max(1, Int((frame.height * scale).rounded()))
        config.ignoreShadowsSingleWindow = true
        config.showsCursor = false
        return try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}
