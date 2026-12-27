import Foundation
import OSLog
import TelemetryDeck

public actor Telemetry {
    public static let shared = Telemetry()

    private static let bundleID = "dev.yl33ly.Music"
    private static let log = Logger(subsystem: bundleID, category: "Telemetry")

    private var isEnabled = false
    private var isApplied = false
    private var isApplying = false
    private var isStarted = false

    public func setEnabled(_ isEnabled: Bool) async {
        self.isEnabled = isEnabled
        guard !isApplying else { return }
        isApplying = true
        while isApplied != self.isEnabled {
            let target = self.isEnabled
            await apply(target)
            isApplied = target
        }
        isApplying = false
    }

    private func apply(_ isEnabled: Bool) async {
        await TelemetryDeck.setAnalyticsDisabled(!isEnabled)
        guard isEnabled, !isStarted else { return }
        isStarted = true
        do {
            try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            try await TelemetryDeck.initialize(
                configuration: Self.configuration, processors: Self.processors(),
                cache: DefaultEventCache(fileURL: Self.folder.appending(path: "unsent.json"))
            )
        } catch {
            Self.log.error("Telemetry not started: \(String(describing: error), privacy: .public)")
        }
    }

    static let configuration = TelemetryDeck.Config(
        appID: "6233C8DE-DCEB-49D6-8E99-B6D2022CE259", namespace: "com.yl33ly"
    )

    private static let folder = URL.cachesDirectory.appending(path: "\(bundleID)/Telemetry", directoryHint: .isDirectory)

    static func processors() -> [any EventProcessor] {
        TelemetryDeck.defaultProcessors().filter { !($0 is AccessibilityProcessor) }
    }
}
