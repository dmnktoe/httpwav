#if !os(watchOS)
import SwiftUI
import Tokens

public struct OnboardingFlow<SignIn: View>: View {
    let isComplete: Bool
    let background: Color
    let onIntroduced: () -> Void
    let onFinish: () -> Void
    let signIn: (Binding<Bool>) -> SignIn

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: OnboardingPage
    @State private var isConnecting = false
    @State private var isOpening = false
    @State private var opening: CGFloat = 0
    @State private var drag: CGPoint?
    @State private var hover: CGPoint?
    @AccessibilityFocusState private var isTitleFocused: Bool

    public init(
        introduces: Bool, isComplete: Bool, background: Color, onIntroduced: @escaping () -> Void,
        onFinish: @escaping () -> Void, @ViewBuilder signIn: @escaping (Binding<Bool>) -> SignIn
    ) {
        self.isComplete = isComplete
        self.background = background
        self.onIntroduced = onIntroduced
        self.onFinish = onFinish
        self.signIn = signIn
        _page = State(initialValue: introduces ? .welcome : .signIn)
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = OnboardingLayout(size: proxy.size, isSigningIn: page == .signIn, isOpening: isOpening)
            ZStack {
                ZStack {
                    background
                        .ignoresSafeArea()
                    stage(layout)
                        .scaleEffect(reduceMotion ? 1 : OpeningShape.stageScale(in: proxy.size, opening: opening))
                }
                .mask {
                    OpeningShape(opening: reduceMotion ? 0 : opening)
                        .fill(.black, style: FillStyle(eoFill: true))
                }
                .opacity(reduceMotion ? 1 - opening : 1)
                if !isOpening {
                    content(layout)
                        .transition(.opacity)
                    bar
                        .frame(maxHeight: .infinity, alignment: .top)
                        .transition(.opacity)
                }
            }
            .contentShape(.rect)
            .simultaneousGesture(swipe(layout), including: page == .signIn ? .subviews : .all)
        }
        .allowsHitTesting(!isOpening)
        .accessibilityHidden(isOpening)
        .sensoryFeedback(.success, trigger: isOpening) { _, isOpening in isOpening }
        .onChange(of: page, initial: true) { if page == .signIn { onIntroduced() } }
        .onChange(of: isComplete) { if isComplete { open() } }
    }

    // MARK: - Stage

    private func stage(_ layout: OnboardingLayout) -> some View {
        WaveStage(formation: formation, pointer: page == .signIn ? nil : drag ?? hover)
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): hover = point
                case .ended: hover = nil
                }
            }
            .frame(width: layout.stage.width, height: layout.stage.height)
            .position(x: layout.stage.midX, y: layout.stage.midY)
    }

    private var formation: WaveFormation {
        isConnecting && !isOpening ? .turning : page.formation
    }

    private func swipe(_ layout: OnboardingLayout) -> some Gesture {
        DragGesture(minimumDistance: OnboardingMetric.dragDistance)
            .onChanged { value in
                drag = CGPoint(x: value.location.x - layout.stage.minX, y: value.location.y - layout.stage.minY)
            }
            .onEnded { value in
                drag = nil
                let way = value.predictedEndTranslation
                guard abs(way.width) > OnboardingMetric.swipeDistance, abs(way.width) > abs(way.height) else { return }
                show(way.width < 0 ? page.next : page.previous)
            }
    }

    // MARK: - Content

    @ViewBuilder
    private func content(_ layout: OnboardingLayout) -> some View {
        Group {
            if page == .signIn {
                signIn($isConnecting)
                    .transition(.opacity)
            } else {
                introduction(isWide: layout.isWide)
                    .transition(.opacity)
            }
        }
        .frame(width: layout.content.width, height: layout.content.height)
        .position(x: layout.content.midX, y: layout.content.midY)
    }

    private func introduction(isWide: Bool) -> some View {
        VStack(alignment: isWide ? .leading : .center, spacing: Spacing.xl) {
            if isWide { Spacer(minLength: 0) }
            ViewThatFits(in: .vertical) {
                text(isWide: isWide)
                ScrollView { text(isWide: isWide) }
            }
            if !isWide { Spacer(minLength: 0) }
            VStack(alignment: isWide ? .leading : .center, spacing: Spacing.xl) {
                OnboardingProgress(page: page)
                Button {
                    show(page.next)
                } label: {
                    Text(page.next == .signIn ? "Sign In" : "Continue")
                        .frame(maxWidth: isWide ? OnboardingMetric.buttonWidth : .infinity)
                        .foregroundStyle(Palette.onAccent)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.extraLarge)
                .fontWeight(.semibold)
                .keyboardShortcut(.defaultAction)
            }
            if isWide { Spacer(minLength: 0) }
        }
        .padding(.bottom, isWide ? 0 : Spacing.l)
    }

    private func text(isWide: Bool) -> some View {
        VStack(alignment: isWide ? .leading : .center, spacing: Spacing.m) {
            Text(page.title)
                .font(.largeTitle.weight(page == .welcome ? .regular : .bold))
                .tracking(OnboardingMetric.titleTracking)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Text(page.detail)
                .font(.title3)
                .foregroundStyle(.secondary)
            if !page.highlights.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.s) { highlights }
                    VStack(alignment: isWide ? .leading : .center, spacing: Spacing.s) { highlights }
                }
                .padding(.top, Spacing.xs)
            }
        }
        .multilineTextAlignment(isWide ? .leading : .center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: isWide ? .leading : .center)
        .id(page)
        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
    }

    private var highlights: some View {
        ForEach(page.highlights) { highlight in
            Label(highlight.title, systemImage: highlight.id)
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, Spacing.s)
                .background(.quaternary, in: .capsule)
        }
    }

    private var bar: some View {
        HStack {
            if let previous = page.previous {
                Button("Back", systemImage: "chevron.backward") { show(previous) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .disabled(isConnecting)
            }
            Spacer(minLength: 0)
            if page != .signIn {
                Button("Skip") { show(.signIn) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .padding(Spacing.s)
                    .contentShape(.rect)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, Spacing.l)
        .frame(height: CGFloat(OnboardingLayout.barHeight))
    }

    // MARK: - Actions

    private func show(_ next: OnboardingPage?) {
        guard let next, !isConnecting else { return }
        withAnimation(reduceMotion ? Motion.standard : OnboardingMetric.pageAnimation) {
            page = next
        } completion: {
            isTitleFocused = true
        }
    }

    private func open() {
        withAnimation(reduceMotion ? nil : OnboardingMetric.gatherAnimation) { isOpening = true }
        withAnimation(reduceMotion ? Motion.standard : OnboardingMetric.openAnimation) {
            opening = 1
        } completion: {
            onFinish()
        }
    }
}

private struct OnboardingProgress: View {
    let page: OnboardingPage

    var body: some View {
        HStack(spacing: Spacing.xs + Spacing.xxs) {
            ForEach(OnboardingPage.introduction, id: \.self) { item in
                Capsule()
                    .fill(item == page ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(.quaternary))
                    .frame(width: item == page ? OnboardingMetric.currentMark : OnboardingMetric.mark, height: OnboardingMetric.mark)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Page \(page.rawValue + 1) of \(OnboardingPage.introduction.count)"))
    }
}

private enum OnboardingMetric {
    static let dragDistance: CGFloat = 8
    static let swipeDistance: CGFloat = 120
    static let buttonWidth: CGFloat = 200
    static let titleTracking: CGFloat = -0.4
    static let mark: CGFloat = 7
    static let currentMark: CGFloat = 24
    static let pageAnimation: Animation = .spring(duration: 0.55, bounce: 0.18)
    static let gatherAnimation: Animation = .spring(duration: 0.7, bounce: 0.2)
    static let openAnimation: Animation = .timingCurve(0.7, 0, 0.3, 1, duration: 0.9).delay(0.75)
}
#endif
