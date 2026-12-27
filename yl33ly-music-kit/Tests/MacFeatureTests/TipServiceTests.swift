#if os(macOS)
import Foundation
import Testing
@testable import MacFeature

@Suite("Tips")
struct TipServiceTests {
    private static let payment = TipPayment(amount: 500, token: "{}", transaction: "abc", network: "Visa", instrument: nil)

    private func service(status: Int, body: String = "{}") throws -> TipService {
        let service = TipService(server: "https://tips.example", merchantID: "merchant.example") { request in
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
        return try #require(service)
    }

    @Test("Own amounts take a point or a comma", arguments: [
        ("1", 100), ("7,5", 750), ("7.05", 705), (" 20 ", 2000), ("500", 50000),
    ])
    func amounts(text: String, cents: Int) {
        #expect(TipAmount.cents(from: text) == cents)
    }

    @Test("Anything else is no amount", arguments: [
        "", "0,99", "500,01", "1.000", "1,2,3", "-5", "5 €", ",5", "5,", "99999999999999999999",
    ])
    func invalidAmounts(text: String) {
        #expect(TipAmount.cents(from: text) == nil)
    }

    @Test("Without a server or a merchant id there are no tips")
    func missingSetup() {
        #expect(TipService(server: "", merchantID: "merchant.example") { _ in throw URLError(.badURL) } == nil)
        #expect(TipService(server: "http://tips.example", merchantID: "merchant.example") { _ in throw URLError(.badURL) } == nil)
        #expect(TipService(server: "https://tips.example", merchantID: "") { _ in throw URLError(.badURL) } == nil)
    }

    @Test("The merchant session is passed on as it came")
    func merchantSession() async throws {
        let data = try await service(status: 200, body: #"{"nonce":"1"}"#).merchantSession()
        #expect(String(decoding: data, as: UTF8.self) == #"{"nonce":"1"}"#)
        await #expect(throws: TipError.unavailable) { try await service(status: 503).merchantSession() }
    }

    @Test("A declined card is told apart from a payment without an answer")
    func payments() async throws {
        try await service(status: 200).pay(Self.payment)
        await #expect(throws: TipError.declined) { try await service(status: 402).pay(Self.payment) }
        await #expect(throws: TipError.unavailable) { try await service(status: 429).pay(Self.payment) }
        await #expect(throws: TipError.unconfirmed) { try await service(status: 502).pay(Self.payment) }
        let offline = try #require(TipService(server: "https://tips.example", merchantID: "merchant.example") { _ in
            throw URLError(.timedOut)
        })
        await #expect(throws: TipError.unconfirmed) { try await offline.pay(Self.payment) }
    }
}
#endif
