#if os(iOS)
import DesignSystem
import RemoteLink
import httpwavCore
import SwiftUI
import Tokens
import UIKit

struct RemoteDevicesSheet: View {
    let session: AppModel.Session

    @Environment(\.dismiss) private var dismiss
    @State private var remote = RemoteControl.shared
    @State private var isMoving = false
    @State private var failures = 0

    private static var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    static func symbol(for name: String) -> String {
        name.localizedCaseInsensitiveContains("book") ? "laptopcomputer" : "desktopcomputer"
    }

    var body: some View {
        NavigationStack {
            List {
                nowPlayingSection
                Section {
                    localRow
                    ForEach(remote.devices) { device in
                        deviceRow(device)
                    }
                } footer: {
                    Text("Macs in the same network that are signed in with the same account appear here.")
                }
            }
            .safeAreaBar(edge: .bottom) { moveBar }
            .navigationTitle("Devices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
            .animation(Motion.standard, value: remote.devices.map(\.id))
        }
        .presentationDetents([.medium, .large])
        .tint(Palette.control)
        .sensoryFeedback(.error, trigger: failures)
    }

    // MARK: - Now Playing

    @ViewBuilder
    private var nowPlayingSection: some View {
        if let device = remote.active {
            if let track = device.player.track {
                nowPlaying(title: track.title, detail: track.artist, isPlaying: device.player.isPlaying) {
                    CoverView(id: track.cover, size: .thumbnail, covers: session.covers)
                } indicator: {
                    RemoteLevelIndicator(device: device)
                }
            }
        } else if let station = session.radio.station {
            nowPlaying(title: station.name, detail: session.radio.streamTitle ?? "", isPlaying: session.radio.isPlaying) {
                StationArtworkImage(name: station.name, image: session.radio.stationImage)
            } indicator: {
                LiveLevelIndicator(isAnimating: true, levels: session.radio.spectrum.levels)
            }
        } else if let track = session.playback.track {
            nowPlaying(title: track.title, detail: track.artist, isPlaying: session.playback.isPlaying) {
                CoverView(id: track.coverArt, size: .thumbnail, covers: session.covers)
            } indicator: {
                LiveLevelIndicator(isAnimating: true, levels: session.playback.spectrum.levels)
            }
        }
    }

    private func nowPlaying(
        title: String, detail: String, isPlaying: Bool,
        @ViewBuilder artwork: () -> some View, @ViewBuilder indicator: () -> some View
    ) -> some View {
        Section {
            HStack(spacing: Spacing.l) {
                artwork()
                    .frame(width: Self.artworkSide, height: Self.artworkSide)
                    .clipShape(.rect(cornerRadius: Radius.tile, style: .continuous))
                    .elevation(.tile)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: title)
                        .font(.headline)
                    if !detail.isEmpty {
                        Text(verbatim: detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isPlaying {
                    indicator()
                        .foregroundStyle(.tint)
                        .frame(width: Self.levelSide, height: Self.levelSide)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
            .listRowInsets(EdgeInsets(top: 0, leading: Spacing.xs, bottom: 0, trailing: Spacing.s))
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Devices

    private var localRow: some View {
        let playback = session.playback
        let radio = session.radio
        let detail = radio.station?.name ?? playback.track.map { Self.summary(title: $0.title, artist: $0.artist) }
        let isSelected = remote.active == nil
        return row(
            symbol: Self.isPad ? "ipad" : "iphone",
            title: Self.isPad ? String(localized: "This iPad") : String(localized: "This iPhone"),
            detail: isSelected && detail != nil ? nil : detail ?? String(localized: "Not Playing"),
            isPlaying: playback.isPlaying || radio.isPlaying,
            isSelected: isSelected
        ) {
            LiveLevelIndicator(isAnimating: true, levels: (radio.isActive ? radio.spectrum : playback.spectrum).levels)
        } action: {
            remote.showLocal()
            dismiss()
        }
    }

    private func deviceRow(_ device: RemoteDevice) -> some View {
        let player = device.player
        let detail = player.track.map { Self.summary(title: $0.title, artist: $0.artist) }
        let isSelected = remote.active?.id == device.id
        return row(
            symbol: Self.symbol(for: device.name),
            title: device.name,
            detail: isSelected && detail != nil ? nil : detail ?? String(localized: "Ready"),
            isPlaying: player.isPlaying,
            isSelected: isSelected
        ) {
            RemoteLevelIndicator(device: device)
        } action: {
            move {
                await remote.takeOver(device, session: session)
                return true
            }
        }
    }

    private static func summary(title: String, artist: String) -> String {
        artist.isEmpty ? title : "\(title) · \(artist)"
    }

    private func row(
        symbol: String, title: String, detail: String?, isPlaying: Bool, isSelected: Bool,
        @ViewBuilder indicator: () -> some View, action: @escaping () -> Void
    ) -> some View {
        let indicator = indicator()
        return Button(action: action) {
            HStack(spacing: Spacing.m) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .frame(width: CoverMetric.row, height: CoverMetric.row)
                    .background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: title)
                        .foregroundStyle(.primary)
                    if let detail {
                        HStack(spacing: Spacing.xs) {
                            if isPlaying {
                                indicator
                                    .frame(width: Self.rowLevelSide, height: Self.rowLevelSide)
                                    .accessibilityHidden(true)
                            }
                            Text(verbatim: detail)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: Spacing.s)
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Moving Playback

    @ViewBuilder
    private var moveBar: some View {
        if let device = remote.active {
            if device.player.track != nil, !device.player.isLive {
                moveControls(note: Text("The queue and the position move along, and the Mac pauses.")) {
                    moveButton(
                        Self.isPad ? String(localized: "Continue on This iPad") : String(localized: "Continue on This iPhone"),
                        systemImage: Self.isPad ? "ipad" : "iphone"
                    ) { await remote.moveHere(from: device, session: session) }
                }
            }
        } else if session.playback.track != nil, session.radio.station == nil, !remote.devices.isEmpty {
            moveControls(note: Text("The queue and the position move along, and this device pauses.")) {
                ForEach(remote.devices) { device in
                    moveButton(
                        String(localized: "Continue on \(device.name)"), systemImage: Self.symbol(for: device.name)
                    ) { await remote.move(to: device, session: session) }
                }
            }
        }
    }

    private func moveControls(note: Text, @ViewBuilder buttons: () -> some View) -> some View {
        VStack(spacing: Spacing.s) {
            buttons()
            moveNote(note)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
    }

    private func moveButton(
        _ title: String, systemImage: String, operation: @escaping @MainActor () async -> Bool
    ) -> some View {
        Button {
            move(operation)
        } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .lineLimit(1)
            }
            .foregroundStyle(isMoving ? AnyShapeStyle(.secondary) : AnyShapeStyle(.white))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .fontWeight(.semibold)
        .disabled(isMoving)
    }

    @ViewBuilder
    private func moveNote(_ text: Text) -> some View {
        if failures > 0 {
            Text("Playback couldn’t be moved. The song may be missing from the other library.")
                .foregroundStyle(Palette.error)
        } else {
            text
        }
    }

    private func move(_ operation: @escaping @MainActor () async -> Bool) {
        guard !isMoving else { return }
        isMoving = true
        Task {
            let moved = await operation()
            isMoving = false
            if moved {
                dismiss()
            } else {
                failures += 1
            }
        }
    }

    private static let artworkSide: CGFloat = 64
    private static let levelSide: CGFloat = 20
    private static let rowLevelSide: CGFloat = 12
}
#endif
