#if os(macOS)
import Foundation

nonisolated enum TipAmount {
    static let suggestions = [300, 500, 1000]
    static let allowed = 100...50000
    static let currency = "EUR"

    static func cents(from text: String) -> Int? {
        let parts = text.trimmingCharacters(in: .whitespaces)
            .split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        guard (1...2).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let euros = Int(parts[0]), euros <= allowed.upperBound / 100
        else { return nil }
        var cents = euros * 100
        if parts.count == 2 {
            guard parts[1].count <= 2, let fraction = Int(parts[1]) else { return nil }
            cents += parts[1].count == 1 ? fraction * 10 : fraction
        }
        return allowed.contains(cents) ? cents : nil
    }

    static func price(_ cents: Int) -> Decimal {
        Decimal(cents) / 100
    }
}

nonisolated enum TipError: Error {
    case unavailable
    case declined
    case unconfirmed
}

nonisolated struct TipPayment: Encodable, Sendable {
    let amount: Int
    let token: String
    let transaction: String
    let network: String?
    let instrument: String?
}

nonisolated struct TipService: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    static let shared = TipService(
        server: Bundle.main.object(forInfoDictionaryKey: "TipsServerURL") as? String,
        merchantID: Bundle.main.object(forInfoDictionaryKey: "ApplePayMerchantID") as? String
    ) { try await URLSession.shared.data(for: $0) }

    let merchantID: String
    private let server: URL
    private let send: Transport

    init?(server: String?, merchantID: String?, send: @escaping Transport) {
        guard let server, let url = URL(string: server), url.scheme == "https", url.host() != nil,
              let merchantID, !merchantID.isEmpty
        else { return nil }
        self.server = url
        self.merchantID = merchantID
        self.send = send
    }

    func merchantSession() async throws -> Data {
        guard let (data, response) = try? await send(request("apple-pay/session", body: Data("{}".utf8))),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { throw TipError.unavailable }
        return data
    }

    func pay(_ payment: TipPayment) async throws {
        let body = try JSONEncoder().encode(payment)
        guard let (_, response) = try? await send(request("apple-pay/payments", body: body)) else {
            throw TipError.unconfirmed
        }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return
        case 402: throw TipError.declined
        case 400, 413, 429: throw TipError.unavailable
        default: throw TipError.unconfirmed
        }
    }

    private func request(_ path: String, body: Data) -> URLRequest {
        var request = URLRequest(url: server.appending(path: path), timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }
}
#endif
