import Foundation
import MachO
import ObjectiveC

protocol TestSuite: NSObject {
    static func run(_ runner: inout TestRunner)
}

@main
struct TestRunner {
    struct Expectations {
        private(set) var passed = true

        mutating func expect(_ condition: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
            guard !condition else { return }
            print("\(file):\(line): \(message)")
            passed = false
        }
    }

    private var passed = 0
    private var failed = 0

    mutating func run(_ name: String, _ body: (inout Expectations) -> Void) {
        var expectations = Expectations()
        body(&expectations)
        if expectations.passed {
            passed += 1
            print("PASS \(name)")
        } else {
            failed += 1
            print("FAIL \(name)")
        }
    }

    static func main() {
        let suites = discoverSuites()
        guard !suites.isEmpty else {
            print("No test suites found")
            exit(EXIT_FAILURE)
        }

        var runner = TestRunner()
        for suite in suites {
            let before = runner.passed + runner.failed
            suite.run(&runner)
            if runner.passed + runner.failed == before {
                print("FAIL \(String(reflecting: suite)) ran no cases")
                runner.failed += 1
            }
        }
        print("\(runner.passed) passed, \(runner.failed) failed")
        exit(runner.failed == 0 ? EXIT_SUCCESS : EXIT_FAILURE)
    }

    private static func discoverSuites() -> [TestSuite.Type] {
        var count: UInt32 = 0
        // Image zero is the executable that owns the test classes.
        guard let image = _dyld_get_image_name(0),
            let names = objc_copyClassNamesForImage(image, &count)
        else { return [] }
        defer { free(names) }

        return (0..<Int(count))
            .compactMap { objc_getClass(names[$0]) as? TestSuite.Type }
            .sorted { String(reflecting: $0) < String(reflecting: $1) }
    }
}
