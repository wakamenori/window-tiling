import AppKit
import ApplicationServices

enum WindowError: Error {
    case accessibilityRequired
    case noFocusedWindow
    case unsupportedWindow
    case noDisplay
    case accessibility(String, AXError)
}

struct ManagedWindow {
    private let element: AXUIElement
    let app: NSRunningApplication
    var bundleID: String { app.bundleIdentifier ?? "unknown" }
    var title: String? { attribute(kAXTitleAttribute) as? String }

    static func focused() throws -> ManagedWindow {
        guard AXIsProcessTrusted() else { throw WindowError.accessibilityRequired }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            throw WindowError.noFocusedWindow
        }

        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.25)
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(application, kAXFocusedWindowAttribute as CFString, &value)
        guard result != .noValue && result != .attributeUnsupported else { throw WindowError.noFocusedWindow }
        guard result == .success else { throw WindowError.accessibility(kAXFocusedWindowAttribute, result) }
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { throw WindowError.noFocusedWindow }
        return try ManagedWindow(app: app, element: value as! AXUIElement)
    }

    static func windows(in app: NSRunningApplication) -> [ManagedWindow] {
        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.15)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement] else { return [] }
        return elements.compactMap { try? ManagedWindow(app: app, element: $0) }
    }

    private init(app: NSRunningApplication, element: AXUIElement) throws {
        self.app = app
        self.element = element
        guard attribute(kAXRoleAttribute) as? String == kAXWindowRole,
              attribute(kAXMinimizedAttribute) as? Bool != true,
              attribute("AXFullScreen") as? Bool != true else {
            throw WindowError.unsupportedWindow
        }
        try checkResizable()
    }

    func isSame(as other: ManagedWindow) -> Bool {
        CFEqual(element, other.element)
    }

    func raise() {
        app.activate()
        AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
    }

    func frame() throws -> CGRect {
        var position = CGPoint.zero
        var size = CGSize.zero
        try read(kAXPositionAttribute, type: .cgPoint, into: &position)
        try read(kAXSizeAttribute, type: .cgSize, into: &size)
        return CGRect(origin: position, size: size)
    }

    func setFrame(_ frame: CGRect) throws {
        var position = frame.origin
        var size = frame.size
        guard let positionValue = AXValueCreate(.cgPoint, &position),
              let sizeValue = AXValueCreate(.cgSize, &size) else {
            throw WindowError.unsupportedWindow
        }

        // Some apps constrain a resize to the space at the current origin.
        try write(kAXPositionAttribute, value: positionValue)
        try write(kAXSizeAttribute, value: sizeValue)
        try write(kAXPositionAttribute, value: positionValue)
    }

    private func checkResizable() throws {
        for name in [kAXPositionAttribute, kAXSizeAttribute] {
            var settable: DarwinBoolean = false
            let result = AXUIElementIsAttributeSettable(element, name as CFString, &settable)
            guard result != .attributeUnsupported else { throw WindowError.unsupportedWindow }
            guard result == .success else { throw WindowError.accessibility(name, result) }
            guard settable.boolValue else { throw WindowError.unsupportedWindow }
        }
    }

    private func attribute(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private func read(_ name: String, type: AXValueType, into output: UnsafeMutableRawPointer) throws {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        guard result == .success else { throw WindowError.accessibility(name, result) }
        guard let value, CFGetTypeID(value) == AXValueGetTypeID(),
              AXValueGetValue(value as! AXValue, type, output) else {
            throw WindowError.unsupportedWindow
        }
    }

    private func write(_ name: String, value: AXValue) throws {
        let result = AXUIElementSetAttributeValue(element, name as CFString, value)
        guard result == .success else { throw WindowError.accessibility(name, result) }
    }
}
