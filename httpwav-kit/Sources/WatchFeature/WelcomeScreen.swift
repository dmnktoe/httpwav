#if os(watchOS)
import Onboarding
import SwiftUI
import Tokens

struct WelcomeScreen: View {
    let message: String

    @State private var page: Page? = .welcome

    private enum Page: CaseIterable {
        case welcome, control, keep, signIn

        var formation: WaveFormation {
            switch self {
            case .welcome: .wave
            case .control: .devices
            case .keep: .covers
            case .signIn: .ring
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Page.allCases, id: \.self) { page in
                        content(page)
                            .padding(.top, proxy.size.height * Self.stageShare)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .id(page)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .background(alignment: .top) {
                WaveStage(formation: (page ?? .welcome).formation)
                    .padding(.horizontal, Spacing.s)
                    .frame(height: proxy.size.height * Self.stageShare)
            }
        }
        .sensoryFeedback(.selection, trigger: page)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: WatchRoute.signIn) {
                    Label(WatchCopy.signIn, systemImage: "person.fill")
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ page: Page) -> some View {
        switch page {
        case .welcome: text(WatchCopy.welcome, message)
        case .control: text(WatchCopy.controlTitle, WatchCopy.controlHint)
        case .keep: text(WatchCopy.keepOnWatch, WatchCopy.keepHint)
        case .signIn:
            VStack(spacing: Spacing.s) {
                Text(WatchCopy.signInHere)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(Self.minimumScale)
                NavigationLink(WatchCopy.signIn, value: WatchRoute.signIn)
            }
        }
    }

    private func text(_ title: String, _ detail: String) -> some View {
        VStack(spacing: Spacing.xs) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(Self.minimumScale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, Spacing.xs)
    }

    private static let stageShare: CGFloat = 0.5
    private static let minimumScale: CGFloat = 0.75
}
#endif
