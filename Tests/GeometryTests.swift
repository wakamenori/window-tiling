import CoreGraphics

@main
enum GeometryTests {
    static func main() {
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
        precondition(primary.workArea == CGRect(x: 0, y: 33, width: 1512, height: 890))
        precondition(portrait.workArea == CGRect(x: -800, y: -1256, width: 800, height: 1256))
        let oddArea = CGRect(x: -800, y: -1256, width: 799, height: 1256)
        let left = Side.left.frame(in: oddArea)
        let right = Side.right.frame(in: oddArea)
        precondition(left == CGRect(x: -800, y: -1256, width: 399, height: 1256))
        precondition(right == CGRect(x: -401, y: -1256, width: 400, height: 1256))
        precondition(left.union(right) == oddArea)
        precondition(portrait.appKitFrame(for: right) == CGRect(x: -401, y: 982, width: 400, height: 1256))

        let spanningWindow = CGRect(x: -300, y: -400, width: 800, height: 600)
        precondition(
            Display.containingMostOf(spanningWindow, among: [primary, portrait])?.workArea == portrait.workArea)
        let offscreenWindow = CGRect(x: 1600, y: 0, width: 300, height: 200)
        precondition(Display.containingMostOf(offscreenWindow, among: [primary, portrait]) == nil)
        precondition(!primary.workArea.matchesWindowFrame(primary.workArea.insetBy(dx: 0, dy: 2)))
        print("Geometry tests passed")
    }
}
