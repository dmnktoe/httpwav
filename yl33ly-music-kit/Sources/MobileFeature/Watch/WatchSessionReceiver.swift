#if os(iOS)
import Foundation
import WatchConnectivity
import WatchLink

nonisolated final class WatchSessionReceiver: NSObject, WCSessionDelegate, @unchecked Sendable {
    private let onChange: @MainActor @Sendable () -> Void
    private let onRequest: @MainActor @Sendable (Data) async -> Data
    private let onTransferEnd: @MainActor @Sendable () -> Void
    private let onPlay: @MainActor @Sendable (WatchPlay) async -> Void

    private nonisolated struct Reply: @unchecked Sendable {
        let send: (Data) -> Void
    }

    init(
        onChange: @escaping @MainActor @Sendable () -> Void,
        onRequest: @escaping @MainActor @Sendable (Data) async -> Data,
        onTransferEnd: @escaping @MainActor @Sendable () -> Void,
        onPlay: @escaping @MainActor @Sendable (WatchPlay) async -> Void
    ) {
        self.onChange = onChange
        self.onRequest = onRequest
        self.onTransferEnd = onTransferEnd
        self.onPlay = onPlay
        super.init()
    }

    func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?
    ) {
        notify()
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        notify()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        notify()
    }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data, replyHandler: @escaping (Data) -> Void) {
        let onRequest = onRequest
        let reply = Reply(send: replyHandler)
        Task { @MainActor in
            reply.send(await onRequest(messageData))
        }
    }

    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
        let onTransferEnd = onTransferEnd
        Task { @MainActor in onTransferEnd() }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let play = WatchWire.play(in: userInfo) else { return }
        let onPlay = onPlay
        Task { @MainActor in await onPlay(play) }
    }

    private func notify() {
        let onChange = onChange
        Task { @MainActor in onChange() }
    }
}
#endif
