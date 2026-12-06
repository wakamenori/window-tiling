import CoreGraphics
import Foundation
import WindowTilingCore

final class GeometryTests: NSObject, TestSuite {
    static func run(_ runner: inout TestRunner) {
        let desktopTop: CGFloat = 982
        let primary = Display(
            bounds: CGRect(x: 0, y: 0, width: 1512, height: 982),
            workArea: CGRect(x: 0, y: 59, width: 1512, height: 890),
            desktopTop: desktopTop
        )
        let portrait = Display(
            bounds: CGRect(x: -800, y: 982, width: 800, height: 1280),
            workArea: CGRect(x: -800, y: 982, width: 800, height: 1256),
            desktopTop: desktopTop
        )
        runner.run("Converts work areas to desktop coordinates") { test in
            test.expect(
                primary.workArea == CGRect(x: 0, y: 33, width: 1512, height: 890), "Unexpected primary work area")
            test.expect(
                portrait.workArea == CGRect(x: -800, y: -1256, width: 800, height: 1256),
                "Unexpected portrait work area")
        }

        let oddArea = CGRect(x: -800, y: -1256, width: 799, height: 1256)
        let left = Side.left.frame(in: oddArea)
        let right = Side.right.frame(in: oddArea)
        runner.run("Splits odd widths without leaving a gap") { test in
            test.expect(left == CGRect(x: -800, y: -1256, width: 399, height: 1256), "Unexpected left frame")
            test.expect(right == CGRect(x: -401, y: -1256, width: 400, height: 1256), "Unexpected right frame")
            test.expect(left.union(right) == oddArea, "The halves must cover the original area")
        }
        runner.run("Converts the right half back to AppKit coordinates") { test in
            test.expect(
                portrait.appKitFrame(for: right) == CGRect(x: -401, y: 982, width: 400, height: 1256),
                "Unexpected AppKit frame")
        }

        runner.run("Chooses the display with the most overlap") { test in
            let spanningWindow = CGRect(x: -300, y: -400, width: 800, height: 600)
            test.expect(
                Display.containingMostOf(spanningWindow, among: [primary, portrait])?.workArea == portrait.workArea,
                "Expected the portrait display")
        }
        runner.run("Finds no display for an offscreen window") { test in
            let offscreenWindow = CGRect(x: 1600, y: 0, width: 300, height: 200)
            test.expect(
                Display.containingMostOf(offscreenWindow, among: [primary, portrait]) == nil,
                "Expected no overlapping display")
        }
        runner.run("Rejects frame edges two points apart") { test in
            test.expect(
                !primary.workArea.matchesWindowFrame(primary.workArea.insetBy(dx: 0, dy: 2)),
                "Expected the inset frame to differ")
        }
    }
}
