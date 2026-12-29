import XCTest
@testable import SlowDownRadijo

/// The streams' addresses (1.8.1). As `StreamAddressesTest.kt` on Android.
final class StreamAddressesTests: XCTestCase {
    private let answer = #"{"aac": "https://a.example/x.aac", "mp3": "https://b.example/x.mp3"}"#

    func testTheBundledAddresses() {
        XCTAssertEqual(StreamAddresses.bundled.url(of: .mp3).absoluteString, "https://stream.slowdownradijo.cz/slowdown.mp3")
        XCTAssertEqual(StreamAddresses.bundled.url(of: .aac).absoluteString, "https://stream.slowdownradijo.cz/slowdown.aac")
    }

    /// What `stream_addresses()` answers (045_stream_addresses.sql).
    func testTheServersAddresses() throws {
        let addresses = try XCTUnwrap(StreamAddresses.parse(Data(answer.utf8)))
        XCTAssertEqual(addresses.url(of: .mp3).absoluteString, "https://b.example/x.mp3")
        XCTAssertEqual(addresses.url(of: .aac).absoluteString, "https://a.example/x.aac")
    }

    func testAnswersThatCantBeTheAddresses() {
        for text in ["", "null", "{}", "[]", #"{"mp3": "https://b.example/x.mp3"}"#, #"{"mp3": "https://b.example/x.mp3", "aac": null}"#,
                     #"{"mp3": "http://b.example/x.mp3", "aac": "https://a.example/x.aac"}"#, #"{"mp3": "https://", "aac": "https://a.example/x.aac"}"#] {
            XCTAssertNil(StreamAddresses.parse(Data(text.utf8)), text)
        }
    }

    /// A wrong address on the server doesn't silence the radio.
    func testReconnectsReachTheBundledAddresses() throws {
        let server = try XCTUnwrap(StreamAddresses.parse(Data(answer.utf8)))
        let bundled = (0...8).map { StreamAddresses.url(of: .mp3, attempt: $0, server: server) == StreamAddresses.bundled.mp3 }
        XCTAssertEqual(bundled, [false, false, false, true, true, false, false, true, true])
    }
}
