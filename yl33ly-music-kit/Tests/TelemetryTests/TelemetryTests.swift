import TelemetryDeck
import Testing
@testable import Telemetry

@Suite("Telemetry")
struct TelemetryTests {
    @Test("Accessibility settings are never sent")
    func leavesOutAccessibility() {
        let processors = Telemetry.processors()
        #expect(!processors.contains { $0 is AccessibilityProcessor })
        #expect(processors.contains { $0 is SessionTrackingProcessor })
    }
}
