#if os(tvOS)
import CoreGraphics
import DesignSystem
import NavidromeKit
import yl33lyMusicCore
import SwiftUI

struct RadioScreen: View {
    let session: AppModel.Session

    private var radio: RadioPlayer { session.radio }

    var body: some View {
        ScrollView {
            CardGrid {
                ForEach(radio.stations) { StationCard(station: $0, radio: radio) }
            }
        }
        .overlay { placeholder }
        .task {
            if !radio.hasLoadedStations { await radio.loadStations() }
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if radio.stations.isEmpty {
            if radio.isLoadingStations || !radio.hasLoadedStations {
                ProgressView()
            } else if let error = radio.stationsError {
                ContentUnavailableView {
                    Label("Stations Unavailable", systemImage: "wifi.slash")
                } description: {
                    Text(verbatim: error)
                } actions: {
                    Button("Try Again") {
                        Task { await radio.loadStations() }
                    }
                }
            } else {
                ContentUnavailableView(
                    "No Radio Stations", systemImage: "dot.radiowaves.left.and.right",
                    description: Text("An administrator can add internet radio stations in Navidrome’s web interface.")
                )
            }
        }
    }
}

private struct StationCard: View {
    let station: InternetRadioStation
    let radio: RadioPlayer

    @State private var icon: CGImage?
    @AppStorage(SettingsKey.usesStationWebsites) private var usesStationWebsites = true
    @Environment(PlayerPresenter.self) private var player

    private struct IconRequest: Equatable {
        let station: InternetRadioStation
        let isAllowed: Bool
    }

    private var isCurrent: Bool { radio.station?.id == station.id }

    var body: some View {
        Button {
            if !isCurrent || !radio.isPlaying { radio.play(station) }
            player.present()
        } label: {
            CardLabel(title: station.name, detail: detail) {
                StationArtworkImage(name: station.name, image: icon)
                    .cardArtwork()
            }
        }
        .buttonStyle(.borderless)
        .disabled(station.streamURL == nil)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .task(id: IconRequest(station: station, isAllowed: usesStationWebsites)) {
            icon = usesStationWebsites ? await StationIcons.shared.image(for: station) : nil
        }
    }

    private var detail: String {
        if isCurrent { return radio.streamTitle ?? radio.statusText }
        return station.homePageURL?.host() ?? String(localized: "Internet Radio")
    }
}

extension RadioPlayer {
    var statusText: String {
        if hasFailed { return String(localized: "Not Available") }
        return switch status {
        case .loading: String(localized: "Connecting…")
        case .playing: String(localized: "Live")
        case .paused: String(localized: "Paused")
        case .stopped: ""
        }
    }
}
#endif
