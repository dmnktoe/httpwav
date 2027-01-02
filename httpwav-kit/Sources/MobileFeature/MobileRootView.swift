#if os(iOS)
import CoreSpotlight
import Foundation
import NowPlayingShare
import Onboarding
import httpwavCore
import SwiftUI

struct MobileRootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.syncOnActivate) private var syncOnActivate = true
    @AppStorage(SettingsKey.hasSeenIntroduction) private var hasSeenIntroduction = false
    @State private var isSettingUp = false
    @State private var widgetLink: WidgetLink?
    @State private var requestedItem: AppModel.LibraryItem?
    @State private var sceneID = UUID()

    var body: some View {
        Group {
            switch app.stage {
            case .launching:
                ProgressView()
            case .needsSetup:
                Color.clear
            case .ready:
                if let session = app.session {
                    MainTabView(session: session, widgetLink: $widgetLink, requestedItem: $requestedItem)
                        .modelContainer(session.library.container)
                        .id(session.library.location.serverID)
                }
            }
        }
        .overlay {
            if isSettingUp || app.stage == .needsSetup {
                OnboardingFlow(
                    introduces: !hasSeenIntroduction && app.accounts.isEmpty, isComplete: app.stage == .ready,
                    background: Color(uiColor: .systemGroupedBackground),
                    onIntroduced: { hasSeenIntroduction = true }, onFinish: { isSettingUp = false }
                ) { isConnecting in
                    SignInView(isConnecting: isConnecting)
                }
            }
        }
        .onChange(of: app.stage, initial: true) { _, stage in
            switch stage {
            case .launching: break
            case .needsSetup: isSettingUp = true
            case .ready: hasSeenIntroduction = true
            }
        }
        .task { await app.start() }
        .whatsNewSheet(stage: app.stage)
        .onChange(of: HomeScreenActions.Inputs(session: app.session), initial: true) {
            HomeScreenActions.shared.publish(session: app.session)
        }
        .onOpenURL { url in
            widgetLink = WidgetLink(url: url)
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
            Task { requestedItem = await app.openSearchResult(identifier) }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            RemoteControl.shared.setForeground(phase != .background, scene: sceneID)
            if phase == .active, app.stage == .launching { Task { await app.start() } }
            if phase == .active, syncOnActivate { app.refreshIfStale() }
            if phase == .background { BackgroundRefresh.schedule() }
        }
    }
}
#endif

