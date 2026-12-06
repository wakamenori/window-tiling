import Carbon

enum Placement: UInt32, CaseIterable {
    case maximize = 1, left, right

    var shortcut: (code: Int, label: String) {
        switch self {
        case .maximize: (kVK_Return, "⌃⌥ Return")
        case .left: (kVK_LeftArrow, "⌃⌥ ←")
        case .right: (kVK_RightArrow, "⌃⌥ →")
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

    private static let signature: OSType = 0x5754494C
    private let onPlacement: (Placement) -> Void
    private var registrations: [Placement: Registration] = [:]
    private var handler: EventHandlerRef?

    init(onPlacement: @escaping (Placement) -> Void) {
        self.onPlacement = onPlacement
    }

    var hasFailures: Bool {
        registrations.values.contains { if case .failed = $0 { true } else { false } }
    }

    var statusText: String {
        Placement.allCases.map { placement in
            let label = placement.shortcut.label
            switch registrations[placement] {
            case .registered: return "\(label)　登録済み"
            case .failed(OSStatus(eventHotKeyExistsErr)): return "\(label)　使用中"
            case let .failed(status): return "\(label)　登録失敗（\(status)）"
            case nil: return "\(label)　未登録"
            }
        }.joined(separator: "\n")
    }

    func register() {
        if handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
                guard let context, let event else { return OSStatus(eventNotHandledErr) }
                return MainActor.assumeIsolated {
                    var key = EventHotKeyID()
                    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                                   EventParamType(typeEventHotKeyID), nil,
                                                   MemoryLayout<EventHotKeyID>.size, nil, &key)
                    guard status == noErr, key.signature == Shortcuts.signature,
                          let placement = Placement(rawValue: key.id) else {
                        return OSStatus(eventNotHandledErr)
                    }
                    Unmanaged<Shortcuts>.fromOpaque(context).takeUnretainedValue().onPlacement(placement)
                    return noErr
                }
            }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
            if status != noErr {
                for placement in Placement.allCases { registrations[placement] = .failed(status) }
                return
            }
        }

        for placement in Placement.allCases {
            if case .registered = registrations[placement] { continue }
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(placement.shortcut.code), UInt32(controlKey | optionKey),
                EventHotKeyID(signature: Self.signature, id: placement.rawValue),
                GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &reference
            )
            if let reference, status == noErr {
                registrations[placement] = .registered(reference)
            } else {
                registrations[placement] = .failed(status)
            }
        }
    }

    func unregister() {
        for registration in registrations.values {
            if case let .registered(reference) = registration { UnregisterEventHotKey(reference) }
        }
        registrations.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
