#if os(iOS)
import StoreKit
import SwiftUI
import Tokens

struct TipScreen: View {
    @State private var jar = TipJar.shared

    var body: some View {
        Form {
            Section {
                ForEach(jar.products) { product in
                    ProductView(product) {
                        Image(systemName: "heart.fill")
                            .font(.title)
                            .foregroundStyle(.pink)
                            .accessibilityHidden(true)
                    }
                    .productViewStyle(.compact)
                }
            } footer: {
                Text("httpwav is free, and every feature stays free. A tip is voluntary and unlocks nothing.")
            }
            if let outcome = jar.outcome {
                Section {
                    switch outcome {
                    case .paid: Label("Thank you for your tip.", systemImage: "heart.fill")
                    case .pending: Label("Your tip is waiting for approval.", systemImage: "clock")
                    case .failed: Label("The payment couldn’t be started. Try again later.", systemImage: "exclamationmark.triangle")
                    }
                }
            }
        }
        .animation(Motion.quick, value: jar.outcome)
        .onInAppPurchaseStart { _ in jar.purchaseStarted() }
        .onInAppPurchaseCompletion { _, result in await jar.purchaseEnded(result) }
        .onDisappear { jar.purchaseStarted() }
        .navigationTitle("Leave a Tip")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
