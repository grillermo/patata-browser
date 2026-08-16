import Foundation
import Testing
@testable import PatatataBrowser

@Suite("URL policy")
struct URLPolicyTests {
    @Test func exactHTTPSHostIsAllowed() throws {
        #expect(URLPolicy.allows(try #require(URL(string: "https://tinyfingers.net/"))))
        #expect(URLPolicy.allows(try #require(URL(string: "https://TINYFINGERS.NET/play?x=1"))))
    }

    @Test func otherSchemesAreRejected() throws {
        for value in ["http://tinyfingers.net/", "file:///tmp/page.html", "javascript:alert(1)"] {
            #expect(!URLPolicy.allows(try #require(URL(string: value))))
        }
    }

    @Test func lookalikeAndSubdomainHostsAreRejected() throws {
        for value in [
            "https://www.tinyfingers.net/",
            "https://evil.tinyfingers.net/",
            "https://tinyfingers.net.evil.example/",
            "https://tinyfingers.net@evil.example/",
        ] {
            #expect(!URLPolicy.allows(try #require(URL(string: value))))
        }
    }

    @Test func missingHostIsRejected() throws {
        #expect(!URLPolicy.allows(try #require(URL(string: "https:tinyfingers.net"))))
    }
}
