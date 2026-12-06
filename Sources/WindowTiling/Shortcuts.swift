import Carbon
import WindowTilingCore

enum Placement: UInt32, CaseIterable {
    case maximize = 1
    case left, right

    var keys: [(code: Int, label: String)] {
        switch self {
        case .maximize: [(kVK_Return, "Return"), (kVK_ANSI_K, "K")]
        case .left: [(kVK_LeftArrow, "←"), (kVK_ANSI_H, "H")]
        case .right: [(kVK_RightArrow, "→"), (kVK_ANSI_L, "L")]
        }
    }

    var action: String {
        switch self {
        case .maximize: "最大化"
        case .left: "左に配置"
        case .right: "右に配置"
        }
    }

    var side: Side? {
        switch self {
        case .maximize: nil
        case .left: .left
        case .right: .right
        }
    }
}

@MainActor
final class Shortcuts {
    private enum Registration {
        case registered(EventHotKeyRef)
        case failed(OSStatus)
    }

    private static let signature: OSType = 0x5754_494C
    private let onPlacement: (Placement, Int) -> Void
    private struct Key: Hashable {
        let placement: Placement
        let index: Int

        static let all = Placement.allCases.flatMap { placement in
            placement.keys.indices.map { Key(placement: placement, index: $0) }
        }

        init(placement: Placement, index: Int) {
            self.placement = placement
            self.index = index
        }

        init?(id: UInt32) {
            guard let placement = Placement(rawValue: id >> 8), placement.keys.indices.contains(Int(id & 0xFF)) else {
                return nil
            }
            self.init(placement: placement, index: Int(id & 0xFF))
        }

        var id: UInt32 { placement.rawValue << 8 | UInt32(index) }
        var code: Int { placement.keys[index].code }
    }

    private var registrations: [Key: Registration] = [:]
    private var handler: EventHandlerRef?

    init(onPlacement: @escaping (Placement, Int) -> Void) {
        self.onPlacement = onPlacement
    }

    var hasFailures: Bool {
        Key.all.contains { key in
            guard key.index == 0 else { return false }
            if case .registered = registrations[key] { return false }
            return true
        }
    }

    struct Row {
        let keys: String
        let action: String
        let problem: String?
    }

    var rows: [Row] {
        [Placement.left, .right, .maximize].map { placement in
            let problems = Key.all.filter { $0.placement == placement }.compactMap { key -> String? in
                let name = "⌃⌥ \(placement.keys[key.index].label)"
                switch registrations[key] {
                case .registered: return nil
                case .failed(OSStatus(eventHotKeyExistsErr)): return "\(name) は他のアプリが使用中"
                case .failed(let status): return "\(name) を登録できません（\(status)）"
                case nil: return "\(name) は未登録"
                }
            }
            return Row(
                keys: "⌃⌥ " + placement.keys.map(\.label).joined(separator: " / "),
                action: placement.action,
                problem: problems.isEmpty ? nil : problems.joined(separator: "、"))
        }
    }

    func register() {
        if handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(
                GetApplicationEventTarget(),
                { _, event, context in
                    guard let context, let event else { return OSStatus(eventNotHandledErr) }
                    return MainActor.assumeIsolated {
                        var key = EventHotKeyID()
                        let status = GetEventParameter(
                            event, EventParamName(kEventParamDirectObject),
                            EventParamType(typeEventHotKeyID), nil,
                            MemoryLayout<EventHotKeyID>.size, nil, &key)
                        guard status == noErr, key.signature == Shortcuts.signature,
                            let shortcut = Key(id: key.id)
                        else {
                            return OSStatus(eventNotHandledErr)
                        }
                        Unmanaged<Shortcuts>.fromOpaque(context).takeUnretainedValue().onPlacement(
                            shortcut.placement, shortcut.code)
                        return noErr
                    }
                }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
            if status != noErr {
                for key in Key.all { registrations[key] = .failed(status) }
                return
            }
        }

        for key in Key.all {
            if case .registered = registrations[key] { continue }
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(key.code), UInt32(controlKey | optionKey),
                EventHotKeyID(signature: Self.signature, id: key.id),
                GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &reference
            )
            if let reference, status == noErr {
                registrations[key] = .registered(reference)
            } else {
                registrations[key] = .failed(status)
            }
        }
    }

    func unregister() {
        for registration in registrations.values {
            if case .registered(let reference) = registration { UnregisterEventHotKey(reference) }
        }
        registrations.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
