import Foundation
import Darwin

private final class NoDNSRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum Source: String, Sendable, Identifiable {
    case mac = "macOS", cloudflare = "Cloudflare", google = "Google"
    var id: String { rawValue }
}

extension RecordType {
    var code: Int {
        switch self {
        case .A: 1
        case .NS: 2
        case .CNAME: 5
        case .SOA: 6
        case .MX: 15
        case .TXT: 16
        case .AAAA: 28
        case .SRV: 33
        case .CAA: 257
        }
    }
}

struct Reply: Sendable {
    var records: [String] = []
    var ttl: Int?
    var failure: String?
    var valid: Bool { failure == nil && !records.isEmpty }

    static func decode(_ data: Data, type: RecordType) throws -> Reply {
        struct Message: Decodable {
            struct Entry: Decodable { let type: Int; let TTL: Int; let data: String }
            let Status: Int
            let Answer: [Entry]?
            let TC: Bool?
        }
        let message = try JSONDecoder().decode(Message.self, from: data)
        if message.TC == true { return Reply(failure: "TC") }
        guard message.Status == 0 else {
            let code = [1:"FORMERR", 2:"SERVFAIL", 3:"NXDOMAIN", 5:"REFUSED"][message.Status]
            return Reply(failure: code ?? "RCODE \(message.Status)")
        }
        let entries = (message.Answer ?? []).filter { $0.type == type.code }
        return Reply(records: Array(Set(entries.map(\.data))).sorted(), ttl: entries.map(\.TTL).min())
    }
}

extension DNSQuery {
    var sources: [Source] {
        var result: [Source] = type.isAddress ? [.mac] : []
        if compare { result += [.cloudflare, .google] }
        return result
    }

    func request(_ source: Source) -> URLRequest? {
        guard sources.contains(source), source != .mac else { return nil }
        let base = source == .google ? "https://dns.google/resolve" : "https://cloudflare-dns.com/dns-query"
        var parts = URLComponents(string: base)
        parts?.queryItems = [URLQueryItem(name: "name", value: host), URLQueryItem(name: "type", value: type.rawValue)]
        guard let url = parts?.url else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.setValue("application/dns-json", forHTTPHeaderField: "Accept")
        return request
    }

    func resolve(_ source: Source) async -> Reply {
        if source == .mac && type.isAddress {
            return await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: systemLookup())
                }
            }
        }
        guard let request = request(source) else { return Reply(failure: "DNS") }
        let session = URLSession(configuration: .ephemeral, delegate: NoDNSRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return Reply(failure: "HTTP") }
            return try Reply.decode(data, type: type)
        } catch { return Reply(failure: "DoH") }
    }

    private func systemLookup() -> Reply {
        var hints = addrinfo()
        hints.ai_family = type == .A ? AF_INET : AF_INET6
        hints.ai_socktype = SOCK_STREAM
        var results: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(host + ".", nil, &hints, &results)
        guard status == 0, let first = results else {
            return status == EAI_NONAME || status == EAI_NODATA ? Reply() : Reply(failure: "DNS \(status)")
        }
        defer { freeaddrinfo(first) }
        var records = Set<String>()
        var node = results
        while let info = node?.pointee {
            var bytes = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(info.ai_addr, info.ai_addrlen, &bytes, socklen_t(bytes.count), nil, 0, NI_NUMERICHOST) == 0 {
                records.insert(String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self))
            }
            node = info.ai_next
        }
        return Reply(records: records.sorted())
    }

    func status(_ replies: [Source: Reply]) -> String {
        if replies.count < sources.count { return "loading" }
        if replies.values.contains(where: { $0.failure != nil }) { return "partial" }
        if replies.values.allSatisfy({ $0.records.isEmpty }) { return "empty" }
        if Set(replies.values.map { Set($0.records) }).count > 1 { return "different" }
        return replies.count > 1 ? "match" : "found"
    }
}
