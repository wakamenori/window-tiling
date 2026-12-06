import CoreGraphics

package enum Side {
    case left, right

    package var opposite: Side { self == .left ? .right : .left }

    package func frame(in area: CGRect) -> CGRect {
        let split = (area.width / 2).rounded(.down)
        switch self {
        case .left:
            return CGRect(x: area.minX, y: area.minY, width: split, height: area.height)
        case .right:
            return CGRect(x: area.minX + split, y: area.minY, width: area.width - split, height: area.height)
        }
    }
}

package struct Display: Equatable {
    package let bounds: CGRect
    package let workArea: CGRect
    let desktopTop: CGFloat

    package init(bounds: CGRect, workArea: CGRect, desktopTop: CGFloat) {
        self.desktopTop = desktopTop
        self.bounds = CGRect(
            x: bounds.minX, y: desktopTop - bounds.maxY,
            width: bounds.width, height: bounds.height)
        self.workArea = CGRect(
            x: workArea.minX, y: desktopTop - workArea.maxY,
            width: workArea.width, height: workArea.height)
    }

    package func appKitFrame(for frame: CGRect) -> CGRect {
        CGRect(x: frame.minX, y: desktopTop - frame.maxY, width: frame.width, height: frame.height)
    }

    package static func containingMostOf(_ window: CGRect, among displays: [Display]) -> Display? {
        var best: Display?
        var greatestArea: CGFloat = 0
        for display in displays {
            let overlap = window.intersection(display.bounds)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > greatestArea {
                greatestArea = area
                best = display
            }
        }
        return best
    }
}

extension CGRect {
    package func matchesWindowFrame(_ other: CGRect) -> Bool {
        abs(minX - other.minX) <= 1 && abs(minY - other.minY) <= 1
            && abs(maxX - other.maxX) <= 1 && abs(maxY - other.maxY) <= 1
    }
}
