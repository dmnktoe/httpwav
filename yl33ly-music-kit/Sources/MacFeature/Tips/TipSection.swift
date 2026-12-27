#if os(macOS)
import PassKit
import SwiftUI

struct TipSection: View {
    @State private var checkout: TipCheckout
    @State private var choice: Int? = TipAmount.suggestions[1]
    @State private var ownAmount = ""

    init(service: TipService) {
        _checkout = State(initialValue: TipCheckout(service: service))
    }

    private var amount: Int? {
        choice ?? TipAmount.cents(from: ownAmount)
    }

    var body: some View {
        Section {
            Picker("Amount", selection: $choice) {
                ForEach(TipAmount.suggestions, id: \.self) { cents in
                    Text(TipAmount.price(cents), format: .currency(code: TipAmount.currency).precision(.fractionLength(0)))
                        .tag(Int?.some(cents))
                }
                Text("Other").tag(Int?.none)
            }
            .pickerStyle(.segmented)
            if choice == nil {
                TextField("Amount in Euros", text: $ownAmount)
            }
            HStack {
                status
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                PayWithApplePayButton(.tip) {
                    if let amount { checkout.start(amount: amount) }
                } fallback: {
                    Text("Apple Pay isn’t available on this Mac.")
                        .foregroundStyle(.secondary)
                }
                .payWithApplePayButtonStyle(.automatic)
                .frame(width: Self.buttonSize.width, height: Self.buttonSize.height)
                .disabled(amount == nil || checkout.state == .paying)
            }
        } header: {
            Text("Leave a Tip")
        } footer: {
            Text("httpwav is free, and every feature stays free. A tip is voluntary and unlocks nothing. Enter an amount from 1 to 500 euros under “Other”.")
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var status: some View {
        switch checkout.state {
        case .idle, .paying: EmptyView()
        case .paid: Text("Thank you for your tip.")
        case .failed(.declined): Text("Your card was declined.")
        case .failed(.unavailable): Text("The payment couldn’t be started. Try again later.")
        case .failed(.unconfirmed): Text("The payment couldn’t be confirmed. Check your card before you try again.")
        }
    }

    private static let buttonSize = CGSize(width: 180, height: 32)
}
#endif
