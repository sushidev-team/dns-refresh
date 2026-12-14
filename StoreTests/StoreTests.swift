import XCTest

final class StoreTests: XCTestCase {
    func testExternalQueriesRequireConsent() throws {
        for type in RecordType.allCases {
            let q = try XCTUnwrap(DNSQuery("example.org", type: type, compare: false))
            XCTAssertNil(q.request(.google))
            XCTAssertNil(q.request(.cloudflare))
            XCTAssertEqual(q.sources, type.isAddress ? [.mac] : [])
        }
    }

    func testOnlyDomainAndRecordTypeLeaveDevice() throws {
        let q = try XCTUnwrap(DNSQuery("https://bücher.de/private?q=secret#path", type: .MX, compare: true))
        XCTAssertEqual(q.request(.google)?.url?.absoluteString, "https://dns.google/resolve?name=xn--bcher-kva.de&type=MX")
        XCTAssertEqual(q.request(.cloudflare)?.url?.absoluteString, "https://cloudflare-dns.com/dns-query?name=xn--bcher-kva.de&type=MX")
        XCTAssertEqual(q.sources, [.cloudflare,.google])
    }

    func testDecodingAndComparison() throws {
        let bytes = Data(#"{"Status":0,"Answer":[{"type":5,"TTL":100,"data":"alias.net."},{"type":1,"TTL":120,"data":"192.0.2.1"}]}"#.utf8)
        let r = try Reply.decode(bytes, type: .A)
        XCTAssertEqual(r.ttl, 120)
        XCTAssertEqual(r.records, ["192.0.2.1"])
        let q = try XCTUnwrap(DNSQuery("example.org", type: .A, compare: true))
        XCTAssertEqual(q.status([.mac:r, .cloudflare:r, .google:r]), "match")
        XCTAssertEqual(q.status([.mac:Reply(), .cloudflare:r, .google:r]), "different")
        XCTAssertEqual(try Reply.decode(Data(#"{"Status":3}"#.utf8), type: .A).failure, "NXDOMAIN")
        XCTAssertThrowsError(try Reply.decode(Data(), type: .A))
    }
}
