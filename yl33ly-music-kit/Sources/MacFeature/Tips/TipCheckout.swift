#if os(macOS)
import AppKit
import Observation
import OSLog
import PassKit
import yl33lyMusicCore

@Observable
final class TipCheckout: NSObject {
    enum State: Equatable {
        case idle
        case paying
        case paid
        case failed(TipError)
    }

    private(set) var state = State.idle

    @ObservationIgnored private let service: TipService
    @ObservationIgnored private var controller: PKPaymentAuthorizationController?
    @ObservationIgnored private var amount = 0
    @ObservationIgnored private var outcome = State.idle

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "Tips")

    init(service: TipService) {
        self.service = service
    }

    func start(amount: Int) {
        guard state != .paying else { return }
        self.amount = amount
        outcome = .idle
        state = .paying

        let request = PKPaymentRequest()
        request.merchantIdentifier = service.merchantID
        request.merchantCapabilities = .threeDSecure
        request.supportedNetworks = [.visa, .masterCard, .amex]
        request.countryCode = "DE"
        request.currencyCode = TipAmount.currency
        request.paymentSummaryItems = [
            PKPaymentSummaryItem(label: "httpwav", amount: TipAmount.price(amount) as NSDecimalNumber),
        ]

        let controller = PKPaymentAuthorizationController(paymentRequest: request)
        controller.delegate = self
        self.controller = controller
        controller.present { [weak self] isPresented in
            guard !isPresented else { return }
            Task { @MainActor [weak self] in self?.finish(.failed(.unavailable)) }
        }
    }

    private func finish(_ state: State) {
        controller = nil
        self.state = state
    }

    private func fail(_ error: any Error) {
        let error = error as? TipError ?? .unavailable
        Self.log.error("Tip failed: \(String(describing: error), privacy: .public)")
        outcome = .failed(error)
    }
}

extension TipCheckout: PKPaymentAuthorizationControllerDelegate {
    func presentationWindow(for controller: PKPaymentAuthorizationController) -> NSWindow? {
        NSApp.keyWindow
    }

    func paymentAuthorizationControllerDidRequestMerchantSessionUpdate(
        controller: PKPaymentAuthorizationController
    ) async -> PKPaymentRequestMerchantSessionUpdate {
        do {
            let data = try await service.merchantSession()
            guard let session = try JSONSerialization.jsonObject(with: data) as? [AnyHashable: Any] else {
                throw TipError.unavailable
            }
            return PKPaymentRequestMerchantSessionUpdate(
                status: .success, merchantSession: PKPaymentMerchantSession(dictionary: session)
            )
        } catch {
            fail(error)
            return PKPaymentRequestMerchantSessionUpdate(status: .failure, merchantSession: nil)
        }
    }

    func paymentAuthorizationController(
        _ controller: PKPaymentAuthorizationController, didAuthorizePayment payment: PKPayment
    ) async -> PKPaymentAuthorizationResult {
        let token = payment.token
        do {
            try await service.pay(TipPayment(
                amount: amount,
                token: String(decoding: token.paymentData, as: UTF8.self),
                transaction: token.transactionIdentifier,
                network: token.paymentMethod.network?.rawValue,
                instrument: token.paymentMethod.displayName
            ))
            outcome = .paid
            return PKPaymentAuthorizationResult(status: .success, errors: nil)
        } catch {
            fail(error)
            return PKPaymentAuthorizationResult(status: .failure, errors: nil)
        }
    }

    func paymentAuthorizationControllerDidFinish(_ controller: PKPaymentAuthorizationController) {
        controller.dismiss()
        finish(outcome)
    }
}
#endif
