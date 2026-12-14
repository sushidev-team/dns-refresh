import XCTest

final class DNSCacheTests: XCTestCase {
    func testOnlyFixedCommandCanRequestElevation() {
        let commands = DNSCache.script.split(separator: "\n").filter { $0.contains("do shell script") }
        XCTAssertEqual(commands.count, 1)
        XCTAssertTrue(commands.first?.contains(#"do shell script "/usr/bin/killall -HUP mDNSResponder" with prompt"#) == true)
    }

    // Replace the entire privileged statement before running the production control flow.
    private func simulate(_ statement: String) throws -> DNSCache.Result {
        let lines = DNSCache.script.components(separatedBy: "\n")
        let command = try XCTUnwrap(lines.first { $0.contains("do shell script") })
        let source = DNSCache.script.replacingOccurrences(of: command, with: statement)
        guard !source.contains("administrator privileges") else { throw XCTSkip("Unexpected script format") }
        return DNSCache.runScript(source)
    }

    @MainActor
    func testScriptCompilesWithoutRunning() throws {
        var error: NSDictionary?
        let script = try XCTUnwrap(NSAppleScript(source: DNSCache.script))
        XCTAssertTrue(script.compileAndReturnError(&error), "\(String(describing: error))")
    }

    func testScriptResults() throws {
        XCTAssertEqual(try simulate("do shell script \"/usr/bin/true\""), .cleared)
        XCTAssertEqual(try simulate("error number -128"), .cancelled)
        XCTAssertEqual(try simulate("do shell script \"/usr/bin/false\""), .failed)
        XCTAssertEqual(DNSCache.runScript("return \"unknown\""), .failed)
    }

    @MainActor
    func testOnlySuccessUpdatesHistory() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let success = RefreshModel(defaults: defaults) { .cleared }
        XCTAssertNil(success.lastCleared)
        await success.refresh()
        let date = try XCTUnwrap(success.lastCleared)
        for outcome in [DNSCache.Result.cancelled, .failed] {
            let model = RefreshModel(defaults: defaults) { outcome }
            await model.refresh()
            XCTAssertFalse(model.isRunning)
            XCTAssertEqual(model.result, outcome)
            XCTAssertEqual(model.lastCleared, date)
            XCTAssertEqual(RefreshModel(defaults: defaults).lastCleared, date)
        }
    }

    @MainActor
    func testConcurrentClickDoesNotStartAnotherRequest() async {
        var calls = 0
        var pending: CheckedContinuation<DNSCache.Result, Never>?
        let model = RefreshModel {
            calls += 1
            if calls > 1 { return .failed }
            return await withCheckedContinuation { pending = $0 }
        }
        let first = Task { await model.refresh() }
        while pending == nil { await Task.yield() }
        XCTAssertTrue(model.isRunning)
        await model.refresh()
        pending?.resume(returning: .cancelled)
        await first.value
        XCTAssertEqual(calls, 1)
        XCTAssertFalse(model.isRunning)
    }
}
