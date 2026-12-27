#if os(iOS)
import Foundation
import RemoteLink
import yl33lyMusicCore

extension Playback {
    func playOnSelectedDevice(_ trackIDs: [String], startAt index: Int?) {
        let remote = RemoteControl.shared
        if let device = remote.active {
            remote.play(RemoteHandoff(order: trackIDs, index: index ?? 0, seconds: 0), shuffled: nil, on: device, pausing: self)
        } else {
            play(trackIDs: trackIDs, startAt: index)
        }
    }

    func playInOrder(_ trackIDs: [String]) {
        let remote = RemoteControl.shared
        if let device = remote.active {
            remote.play(RemoteHandoff(order: trackIDs, index: 0, seconds: 0), shuffled: false, on: device, pausing: self)
        } else {
            setShuffled(false)
            play(trackIDs: trackIDs, startAt: 0)
        }
    }

    func playShuffled(_ trackIDs: [String]) {
        let remote = RemoteControl.shared
        if let device = remote.active {
            remote.play(RemoteHandoff(shuffling: trackIDs), shuffled: true, on: device, pausing: self)
        } else {
            setShuffled(true)
            play(trackIDs: trackIDs)
        }
    }

    func playOrPause(_ trackIDs: [String], isCurrent: Bool) {
        if pausesHere(isCurrent) {
            togglePlayPause()
        } else {
            playInOrder(trackIDs)
        }
    }

    func continueOnSelectedDevice(albumID: String) {
        let remote = RemoteControl.shared
        guard let device = remote.active, !isPlaying(albumID: albumID) else {
            continueListening(to: albumID)
            return
        }
        let trackIDs = albumTrackIDs(albumID)
        let point = resumePoint.flatMap { $0.albumID == albumID ? $0 : nil }
        let (index, position) = point?.start(in: trackIDs) ?? (0, 0)
        remote.play(RemoteHandoff(order: trackIDs, index: index, seconds: position), shuffled: false, on: device, pausing: self)
    }

    func pausesHere(_ isCurrent: Bool) -> Bool {
        isCurrent && (isPlaying || RemoteControl.shared.active == nil)
    }
}
#endif
