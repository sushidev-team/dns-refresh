import Foundation
import Observation

enum DNSCache {
    enum Result: Equatable, Sendable {
        case cleared, cancelled, failed
    }

    // Only signal the macOS resolver. No user input is passed to the shell.
    static let script = """
        try
            do shell script "/usr/bin/killall -HUP mDNSResponder" with prompt "DNS Refresh möchte den lokalen DNS-Cache leeren." with administrator privileges
            return "cleared"
        on error number -128
            return "cancelled"
        end try
        """

    static func clear() async -> Result {
        await Task.detached(priority: .userInitiated) {
            runScript(script)
        }.value
    }

    static func runScript(_ source: String) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return .failed
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            return .failed
        }
        switch String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) {
        case "cleared": return .cleared
        case "cancelled": return .cancelled
        default: return .failed
        }
    }
}

@MainActor @Observable
final class RefreshModel {
    private(set) var isRunning = false
    private(set) var result: DNSCache.Result?
    private(set) var lastCleared: Date?
    private let defaults: UserDefaults
    private let action: () async -> DNSCache.Result

    init(defaults: UserDefaults = .standard, action: @escaping () async -> DNSCache.Result = DNSCache.clear) {
        self.defaults = defaults
        self.action = action
        lastCleared = defaults.object(forKey: "lastCleared") as? Date
    }

    func refresh() async {
        guard !isRunning else { return }
        isRunning = true
        result = nil
        let outcome = await action()
        if outcome == .cleared {
            lastCleared = Date()
            defaults.set(lastCleared, forKey: "lastCleared")
        }
        result = outcome
        isRunning = false
    }
}
