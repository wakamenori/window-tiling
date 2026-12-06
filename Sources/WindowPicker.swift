import AppKit
import Carbon

@MainActor
final class WindowPicker: NSPanel, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let candidates: [WindowCandidate]
    private let table = NSTableView()
    private let thumbnails: Thumbnails
    private let canCapture = ScreenCapturePermission.isGranted
    private var onFinish: ((WindowCandidate?) -> Void)?
    private var confirmOnControlRelease = false

    override var canBecomeKey: Bool { true }

    init(
        candidates: [WindowCandidate], area: CGRect, thumbnails: Thumbnails,
        onFinish: @escaping (WindowCandidate?) -> Void
    ) {
        self.candidates = candidates
        self.thumbnails = thumbnails
        self.onFinish = onFinish
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        setAccessibilityLabel("反対側に置くウィンドウ")
        animationBehavior = .none
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        delegate = self

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("window"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.headerView = nil
        table.rowHeight = 68
        table.intercellSpacing = NSSize(width: 0, height: 2)
        table.allowsEmptySelection = false
        table.style = .plain
        table.backgroundColor = .clear
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clickCandidate)
        table.setAccessibilityLabel("配置するウィンドウ")

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let footer = NSStackView()
        footer.spacing = 4
        footer.orientation = .vertical
        footer.alignment = .leading
        footer.translatesAutoresizingMaskIntoConstraints = false
        let hint = NSTextField(
            labelWithString:
                "⌃J ⌃K  select    ↩  place    esc  close")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)
        footer.addArrangedSubview(hint)
        if !canCapture {
            let permission = NSButton(title: "Enable thumbnails", target: self, action: #selector(enablePreviews))
            permission.bezelStyle = .inline
            footer.addArrangedSubview(permission)
        }
        let content = PickerBackground()
        content.addSubview(scroll)
        content.addSubview(footer)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -6),
            footer.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            footer.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -12),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
        ])
        contentView = content
        let rows = CGFloat(candidates.count) * (table.rowHeight + table.intercellSpacing.height)
        let width = min(480, area.width - 24)
        let height = min(area.height - 24, rows + 6 + 6 + footer.fittingSize.height + 8)
        setFrame(
            CGRect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height), display: false)
        table.reloadData()
        table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        initialFirstResponder = table
        if canCapture {
            thumbnails.refresh(candidates.map(\.id)) { [weak self] id in
                guard let self, let row = self.candidates.firstIndex(where: { $0.id == id }) else { return }
                self.table.reloadData(forRowIndexes: IndexSet(integer: row), columnIndexes: IndexSet(integer: 0))
            }
        }
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged, confirmOnControlRelease, !event.modifierFlags.contains(.control) {
            confirmSelection()
            return
        }
        if event.type == .keyDown {
            let modifiers = event.modifierFlags.intersection([.control, .option, .shift, .command])
            if modifiers == .control || modifiers == [.control, .option] {
                switch Int(event.keyCode) {
                case kVK_ANSI_N, kVK_ANSI_J:
                    moveSelection(by: 1)
                    return
                case kVK_ANSI_P, kVK_ANSI_K:
                    moveSelection(by: -1)
                    return
                case kVK_ANSI_G:
                    dismiss()
                    return
                default:
                    break
                }
            }
            switch Int(event.keyCode) {
            case kVK_Escape:
                dismiss()
                return
            case kVK_DownArrow where modifiers.isEmpty:
                moveSelection(by: 1, confirmOnRelease: false)
                return
            case kVK_UpArrow where modifiers.isEmpty:
                moveSelection(by: -1, confirmOnRelease: false)
                return
            case kVK_Return where modifiers.isEmpty, kVK_ANSI_KeypadEnter where modifiers.isEmpty:
                confirmSelection()
                return
            default:
                break
            }
        }
        super.sendEvent(event)
    }

    func moveSelection(by offset: Int, confirmOnRelease: Bool = true) {
        guard !candidates.isEmpty else { return }
        let row = ((table.selectedRow + offset) % candidates.count + candidates.count) % candidates.count
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
        if confirmOnRelease { confirmOnControlRelease = true }
    }

    private func confirmSelection() {
        guard candidates.indices.contains(table.selectedRow) else { return }
        finish(candidates[table.selectedRow])
    }

    func windowDidResignKey(_ notification: Notification) {
        dismiss()
    }

    func dismiss() {
        finish(nil)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { candidates.count }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        RoundedRowView()
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let candidate = candidates[row]
        let thumbnail = thumbnails.images[candidate.id]
        let preview = NSImageView()
        preview.image = thumbnail ?? (canCapture ? nil : candidate.window.app.icon)
        preview.imageScaling = .scaleProportionallyDown
        preview.setAccessibilityLabel(thumbnail == nil ? candidate.appName : "ウィンドウのプレビュー")
        if preview.image == nil {
            preview.wantsLayer = true
            preview.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
            preview.layer?.cornerRadius = 4
        }
        let title = NSTextField(labelWithString: candidate.title)
        title.lineBreakMode = .byTruncatingTail
        title.font = .systemFont(ofSize: 13, weight: .medium)
        let app = NSTextField(labelWithString: candidate.appName)
        app.lineBreakMode = .byTruncatingTail
        app.textColor = .secondaryLabelColor
        app.font = .systemFont(ofSize: 11)
        let labels = NSStackView(views: [title, app])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 3
        let rowView = NSView()
        for view in [preview, labels] {
            view.translatesAutoresizingMaskIntoConstraints = false
            rowView.addSubview(view)
        }
        NSLayoutConstraint.activate([
            preview.leadingAnchor.constraint(equalTo: rowView.leadingAnchor, constant: 8),
            preview.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            preview.widthAnchor.constraint(equalToConstant: 90),
            preview.heightAnchor.constraint(equalToConstant: 56),
            labels.leadingAnchor.constraint(equalTo: preview.trailingAnchor, constant: 10),
            labels.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            labels.trailingAnchor.constraint(equalTo: rowView.trailingAnchor, constant: -8),
            title.widthAnchor.constraint(lessThanOrEqualTo: labels.widthAnchor),
            app.widthAnchor.constraint(lessThanOrEqualTo: labels.widthAnchor),
        ])
        return rowView
    }

    @objc private func clickCandidate() {
        guard candidates.indices.contains(table.clickedRow) else { return }
        finish(candidates[table.clickedRow])
    }

    @objc private func enablePreviews() {
        dismiss()
        ScreenCapturePermission.request()
    }

    private func finish(_ candidate: WindowCandidate?) {
        guard let completion = onFinish else { return }
        onFinish = nil
        thumbnails.cancel()
        orderOut(nil)
        completion(candidate)
    }
}

private final class PickerBackground: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }
}

private final class RoundedRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        let color: NSColor =
            isEmphasized ? .selectedContentBackgroundColor : .unemphasizedSelectedContentBackgroundColor
        color.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
    }
}
