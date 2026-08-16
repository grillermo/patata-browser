import Foundation

enum URLPolicy {
    static let homeURL = URL(string: "https://tinyfingers.net/")!

    static func allows(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.lowercased() == "tinyfingers.net"
    }
}
