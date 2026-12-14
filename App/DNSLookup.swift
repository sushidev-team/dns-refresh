import Foundation

enum Resolver: String, Identifiable, Sendable {
    case mac = "Dieser Mac"
    case network = "Netzwerk"
    case cloudflare = "Cloudflare"
    case google = "Google"
    var id: String { rawValue }
    var address: String? {
        switch self {
        case .cloudflare: "cloudflare-dns.com"
        case .google: "dns.google"
        default: nil
        }
    }
}

extension DNSQuery {
    var resolvers: [Resolver] {
        var list: [Resolver] = type.isAddress ? [.mac, .network] : [.network]
        if compare { list += [.cloudflare, .google] }
        return list
    }

    func lookup(_ resolver: Resolver) async -> DNSAnswer {
        guard resolvers.contains(resolver) else { return DNSAnswer(error: "Abfrage deaktiviert") }
        if resolver == .google || resolver == .cloudflare {
            let reply = await resolve(resolver == .google ? .google : .cloudflare)
            return DNSAnswer(values: reply.records, ttl: reply.ttl, server: resolver.address, error: reply.failure)
        }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: run(resolver))
            }
        }
    }

    private func run(_ resolver: Resolver) -> DNSAnswer {
        let process = Process()
        if resolver == .mac {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/dscacheutil")
            process.arguments = ["-q", "host", "-a", "name", host]
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/dig")
            // Ignore personal .digrc defaults and query the fully qualified name.
            process.environment = ["HOME": "/var/empty", "LC_ALL": "C"]
            process.arguments = ["+time=3", "+tries=1", "+noall", "+comments", "+answer",
                                          "+authority", "+stats", "-q", host + ".", "-t", type.rawValue]
        }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return DNSAnswer(error: "Abfrage konnte nicht starten")
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
            if process.isRunning { process.terminate() }
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            return DNSAnswer(error: process.terminationStatus == 9 || process.terminationReason == .uncaughtSignal
                             ? "Zeitüberschreitung" : "Abfrage fehlgeschlagen")
        }
        let output = String(decoding: data, as: UTF8.self)
        guard resolver == .mac else { return parseDig(output) }
        var result = parseMac(output)
        result.rule = activeRule()
        return result
    }

    private func activeRule() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/scutil")
        process.arguments = ["--dns"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return matchingRule(in: String(decoding: data, as: UTF8.self))
    }

    // macOS selects the most specific matching suffix for unscoped lookups.
    func matchingRule(in configuration: String) -> String? {
        let global = configuration.components(separatedBy: "DNS configuration (for ").first ?? ""
        var best = ""
        var addresses = [String]()
        for block in global.components(separatedBy: "resolver #").dropFirst() {
            var domain = ""
            var servers = [String]()
            for line in block.split(separator: "\n") {
                let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard parts.count == 2 else { continue }
                if parts[0] == "domain" { domain = parts[1].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) }
                if parts[0].hasPrefix("nameserver[") { servers.append(parts[1]) }
            }
            guard !domain.isEmpty, !servers.isEmpty, host == domain || host.hasSuffix("." + domain) else { continue }
            if domain.count > best.count {
                best = domain
                addresses = servers
            } else if domain == best {
                addresses += servers
            }
        }
        guard !best.isEmpty else { return nil }
        return "DNS-Regel für " + best + " → " + addresses.joined(separator: ", ")

    }

    func parseMac(_ output: String) -> DNSAnswer {
        let prefix = type == .A ? "ip_address: " : "ipv6_address: "
        let values = output.split(separator: "\n").filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
        return DNSAnswer(values: values)
    }

    func parseDig(_ output: String) -> DNSAnswer {
        var answer = DNSAnswer()
        var status: String?
        var inAnswers = false
        for line in output.split(separator: "\n") {
            if line.hasPrefix(";; ->>HEADER<<-"), let range = line.range(of: "status: ") {
                status = String(line[range.upperBound...].prefix { $0 != "," })
            } else if line.hasPrefix(";; SERVER: ") {
                answer.server = String(line.dropFirst(11).prefix { $0 != "#" })
            } else if line.hasPrefix(";;") {
                inAnswers = line == ";; ANSWER SECTION:"
            } else if inAnswers {
                let fields = line.split(maxSplits: 4, whereSeparator: { $0.isWhitespace })
                guard fields.count == 5, fields[2] == "IN", fields[3] == type.rawValue else { continue }
                answer.values.append(String(fields[4]))
                if let ttl = Int(fields[1]) { answer.ttl = min(answer.ttl ?? ttl, ttl) }
            }
        }
        switch status {
        case "NOERROR": break
        case "NXDOMAIN": answer.error = "Domain unbekannt (NXDOMAIN)"
        case "SERVFAIL": answer.error = "Serverfehler (SERVFAIL)"
        default: answer.error = status ?? "Ungültige DNS-Antwort"
        }
        return answer
    }

    func summary(_ answers: [Resolver: DNSAnswer]) -> String {
        if answers.count < resolvers.count { return "Abfrage läuft …" }
        let records = answers.values.map { Set($0.values) }
        if records.allSatisfy(\.isEmpty) {
            return answers.values.contains { $0.error != nil } ? "Keine verwertbare Antwort" : "Kein \(type.rawValue)-Eintrag gefunden"
        }
        if let local = answers[.mac], local.values.isEmpty {
            return "macOS liefert keine Adresse, andere DNS-Server schon"
        }
        if answers.values.contains(where: { $0.error != nil }) { return "Einzelne Abfragen sind fehlgeschlagen" }
        if Set(records).count > 1 { return "Die Antworten unterscheiden sich" }
        return records.count == 1 ? "Einträge gefunden" : "Die Antworten stimmen überein"
    }
}

struct DNSAnswer: Sendable {
    var values: [String] = []
    var ttl: Int?
    var server: String?
    var error: String?
    var rule: String?
}

extension DNSAnswer {
    func emptyMessage(for resolver: Resolver, type: RecordType) -> String {
        if resolver == .mac {
            return type == .A ? "macOS liefert keine IPv4-Adresse" : "macOS liefert keine IPv6-Adresse"
        }
        return "Kein \(type.rawValue)-Eintrag in der Antwort"
    }
}
