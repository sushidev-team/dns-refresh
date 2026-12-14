import XCTest

final class DNSLookupTests: XCTestCase {
    @MainActor
    func testPrivateLookupCannotContactPublicResolvers() async throws {
        let q = try XCTUnwrap(DNSQuery("internal.example.org", type: .A, compare: false))
        for resolver in [Resolver.cloudflare, .google] {
            let answer = await q.lookup(resolver)
            XCTAssertEqual(answer.error, "Abfrage deaktiviert")
        }
    }

    func testInputNormalization() {
        for input in [" Example.COM. ", "https://Example.com:443/a?secret=1", "example.com/path"] {
            XCTAssertEqual(DNSQuery(input, type: .A, compare: true)?.host, "example.com")
        }
        XCTAssertEqual(DNSQuery("bücher.de", type: .A, compare: true)?.host, "xn--bcher-kva.de")
        XCTAssertNotNil(DNSQuery("_sip._tcp.example.com", type: .SRV, compare: false))
        for input in ["", "ftp://example.com", "https://a@example.com", "-q", "test..de", "1.2.3.4", "example.com;echo", "a b.de"] {
            XCTAssertNil(DNSQuery(input, type: .A, compare: true), input)
        }
    }

    func testLocalOnlyAndSystemAddresses() throws {
        let q = try XCTUnwrap(DNSQuery("example.com", type: .AAAA, compare: false))
        XCTAssertEqual(q.resolvers, [.mac, .network])
        let local = q.parseMac("name: example.com\nip_address: 192.0.2.2\nipv6_address: 2001:db8::1\n")
        XCTAssertEqual(local.values, ["2001:db8::1"])
        XCTAssertEqual(DNSQuery("example.com", type: .TXT, compare: false)?.resolvers, [.network])
    }

    func testAnswerParsing() throws {
        let q = try XCTUnwrap(DNSQuery("example.com", type: .A, compare: false))
        let answer = q.parseDig("""
            ;; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 10
            ;; ANSWER SECTION:
            example.com. 100 IN CNAME test.example.com.
            test.example.com. 200 IN A 192.0.2.3
            test.example.com. 150 IN A 192.0.2.2
            ;; SERVER: 1.1.1.1#53(1.1.1.1)
            """)
        XCTAssertNil(answer.error)
        XCTAssertEqual(answer.server, "1.1.1.1")
        XCTAssertEqual(answer.ttl, 150)
        XCTAssertEqual(answer.values, ["192.0.2.3", "192.0.2.2"])
        XCTAssertEqual(q.summary([.mac: DNSAnswer(values: answer.values.reversed()), .network: answer]), "Die Antworten stimmen überein")
        XCTAssertEqual(q.summary([.mac: DNSAnswer(), .network: answer]), "macOS liefert keine Adresse, andere DNS-Server schon")
    }

    func testNegativeAndTextResponses() throws {
        let q = try XCTUnwrap(DNSQuery("example.com", type: .TXT, compare: true))
        let noRecords = q.parseDig(";; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 0\n;; AUTHORITY SECTION:\nexample.com. 300 IN SOA ns.example.com.")
        XCTAssertTrue(noRecords.values.isEmpty)
        XCTAssertNil(noRecords.error)
        XCTAssertNotNil(q.parseDig(";; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 0").error)
        let txt = q.parseDig(";; ->>HEADER<<- opcode: QUERY, status: NOERROR, id: 0\n;; ANSWER SECTION:\nexample.com. 60 IN TXT \"v=spf1 -all\"")
        XCTAssertEqual(txt.values, ["\"v=spf1 -all\""])
    }

    func testDomainRuleMatchesLongestSuffixAndIgnoresScopedServers() throws {
        let config = """
        resolver #1
          nameserver[0] : 192.0.2.1
        resolver #2
          domain   : example.com
          nameserver[0] : 192.0.2.2
        resolver #3
          domain   : sub.example.com
          nameserver[0] : 2001:db8::5
          nameserver[1] : 192.0.2.3
        DNS configuration (for scoped queries)
        resolver #1
          domain   : www.sub.example.com
          nameserver[0] : 192.0.2.4
        """
        let q = try XCTUnwrap(DNSQuery("www.sub.example.com", type: .A, compare: false))
        XCTAssertEqual(q.matchingRule(in: config), "DNS-Regel für sub.example.com → 2001:db8::5, 192.0.2.3")
        XCTAssertNil(DNSQuery("otherexample.com", type: .A, compare: false)?.matchingRule(in: config))
    }
}
