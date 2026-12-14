import Foundation

enum RecordType: String, CaseIterable, Identifiable, Sendable {
    case A, AAAA, CNAME, MX, TXT, NS, SRV, CAA, SOA
    var id: String { rawValue }
    var isAddress: Bool { self == .A || self == .AAAA }
}

struct DNSQuery: Equatable, Sendable {
    let host: String
    let type: RecordType
    let compare: Bool

    init?(_ input: String, type: RecordType, compare: Bool) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let urlText = text.contains("://") ? text : "https://" + text
        guard let url = URL(string: urlText), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme), url.user == nil, url.password == nil,
              var name = url.host?.lowercased() else { return nil }
        if name.hasSuffix(".") { name.removeLast() }
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, name.utf8.count <= 253,
              labels.last?.contains(where: { $0.isLetter }) == true,
              labels.allSatisfy({ label in
                  (1...63).contains(label.count) && label.first != "-" && label.last != "-" &&
                  label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
              }) else { return nil }
        host = name
        self.type = type
        self.compare = compare
    }

}
